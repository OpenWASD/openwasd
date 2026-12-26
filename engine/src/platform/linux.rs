use crate::controllers::{friendly_name, identify_controller};
use crate::model::{
    ConnectionType, ControllerInputState, DeviceInfo, KeyCode, LogicalButton, MouseButton,
    SystemHealth, VirtualOutputFrame, VirtualTargetType,
};
use crate::platform::PlatformBackend;
use anyhow::{anyhow, Result};
use evdev::{
    uinput::{VirtualDevice, VirtualDeviceBuilder},
    AbsInfo, AbsoluteAxisType, AttributeSet, BusType, Device, EventType, InputEvent, InputId, Key,
    RelativeAxisType, UinputAbsSetup,
};
use std::collections::{BTreeSet, HashMap};
use std::fs::OpenOptions;
use std::os::unix::io::AsRawFd;
use std::path::PathBuf;
use tracing::{info, warn};

struct OpenEvdev {
    device: Device,
    grabbed: bool,
    state: ControllerInputState,
    abs_ranges: HashMap<u16, (i32, i32)>,
}

/// Native Linux backend:
/// - Input: `/dev/input/event*` via `evdev` (supports Stadia USB/BLE, DualSense, DS4, Switch Pro, Xbox, generic HID)
/// - Device hiding: native kernel `EVIOCGRAB` exclusive grab (zero double-input!)
/// - Virtual Gamepad & KB/Mouse: native Linux kernel `/dev/uinput` (zero third-party drivers required!)
pub struct LinuxBackend {
    open_devices: HashMap<String, OpenEvdev>,
    virtual_gamepad: Option<VirtualDevice>,
    virtual_kb_mouse: Option<VirtualDevice>,
    prev_buttons: BTreeSet<LogicalButton>,
    prev_keys: BTreeSet<KeyCode>,
    prev_mouse_buttons: BTreeSet<MouseButton>,
}

impl LinuxBackend {
    pub fn new() -> Self {
        Self {
            open_devices: HashMap::new(),
            virtual_gamepad: None,
            virtual_kb_mouse: None,
            prev_buttons: BTreeSet::new(),
            prev_keys: BTreeSet::new(),
            prev_mouse_buttons: BTreeSet::new(),
        }
    }

    fn uinput_writable() -> bool {
        OpenOptions::new().write(true).open("/dev/uinput").is_ok()
    }

    fn spawn_virtual_gamepad(target: VirtualTargetType) -> Result<VirtualDevice> {
        let mut keys = AttributeSet::<Key>::new();
        for k in [
            Key::BTN_SOUTH,
            Key::BTN_EAST,
            Key::BTN_WEST,
            Key::BTN_NORTH,
            Key::BTN_TL,
            Key::BTN_TR,
            Key::BTN_SELECT,
            Key::BTN_START,
            Key::BTN_MODE,
            Key::BTN_THUMBL,
            Key::BTN_THUMBR,
            Key::BTN_DPAD_UP,
            Key::BTN_DPAD_DOWN,
            Key::BTN_DPAD_LEFT,
            Key::BTN_DPAD_RIGHT,
        ] {
            keys.insert(k);
        }

        let (name, input_id) = match target {
            VirtualTargetType::DualShock4 => (
                "OpenWASD Virtual DualShock 4",
                InputId::new(BusType::BUS_USB, 0x054c, 0x09cc, 0x0111),
            ),
            _ => (
                "OpenWASD Virtual Xbox 360 Controller",
                InputId::new(BusType::BUS_USB, 0x045e, 0x028e, 0x0110),
            ),
        };

        let stick_info = AbsInfo::new(0, -32768, 32767, 16, 128, 0);
        let trig_info = AbsInfo::new(0, 0, 255, 0, 0, 0);

        let dev = VirtualDeviceBuilder::new()?
            .name(name)
            .input_id(input_id)
            .with_keys(&keys)?
            .with_absolute_axis(&UinputAbsSetup::new(AbsoluteAxisType::ABS_X, stick_info))?
            .with_absolute_axis(&UinputAbsSetup::new(AbsoluteAxisType::ABS_Y, stick_info))?
            .with_absolute_axis(&UinputAbsSetup::new(AbsoluteAxisType::ABS_RX, stick_info))?
            .with_absolute_axis(&UinputAbsSetup::new(AbsoluteAxisType::ABS_RY, stick_info))?
            .with_absolute_axis(&UinputAbsSetup::new(AbsoluteAxisType::ABS_Z, trig_info))?
            .with_absolute_axis(&UinputAbsSetup::new(AbsoluteAxisType::ABS_RZ, trig_info))?
            .build()?;

        info!("Spawned Linux uinput virtual controller: {name}");
        Ok(dev)
    }

    fn spawn_virtual_kb_mouse() -> Result<VirtualDevice> {
        let mut keys = AttributeSet::<Key>::new();
        for k in [
            Key::KEY_A, Key::KEY_B, Key::KEY_C, Key::KEY_D, Key::KEY_E, Key::KEY_F, Key::KEY_G,
            Key::KEY_H, Key::KEY_I, Key::KEY_J, Key::KEY_K, Key::KEY_L, Key::KEY_M, Key::KEY_N,
            Key::KEY_O, Key::KEY_P, Key::KEY_Q, Key::KEY_R, Key::KEY_S, Key::KEY_T, Key::KEY_U,
            Key::KEY_V, Key::KEY_W, Key::KEY_X, Key::KEY_Y, Key::KEY_Z,
            Key::KEY_0, Key::KEY_1, Key::KEY_2, Key::KEY_3, Key::KEY_4, Key::KEY_5, Key::KEY_6,
            Key::KEY_7, Key::KEY_8, Key::KEY_9,
            Key::KEY_F1, Key::KEY_F2, Key::KEY_F3, Key::KEY_F4, Key::KEY_F5, Key::KEY_F6,
            Key::KEY_F7, Key::KEY_F8, Key::KEY_F9, Key::KEY_F10, Key::KEY_F11, Key::KEY_F12,
            Key::KEY_SPACE, Key::KEY_ENTER, Key::KEY_ESC, Key::KEY_TAB, Key::KEY_BACKSPACE,
            Key::KEY_DELETE, Key::KEY_LEFTSHIFT, Key::KEY_RIGHTSHIFT, Key::KEY_LEFTCTRL,
            Key::KEY_RIGHTCTRL, Key::KEY_LEFTALT, Key::KEY_RIGHTALT, Key::KEY_LEFTMETA,
            Key::KEY_UP, Key::KEY_DOWN, Key::KEY_LEFT, Key::KEY_RIGHT, Key::KEY_SYSRQ,
            Key::KEY_HOME, Key::KEY_END, Key::KEY_PAGEUP, Key::KEY_PAGEDOWN,
            Key::KEY_VOLUMEUP, Key::KEY_VOLUMEDOWN, Key::KEY_MUTE, Key::KEY_PLAYPAUSE,
            Key::KEY_NEXTSONG, Key::KEY_PREVIOUSSONG,
            Key::BTN_LEFT, Key::BTN_RIGHT, Key::BTN_MIDDLE, Key::BTN_SIDE, Key::BTN_EXTRA,
        ] {
            keys.insert(k);
        }

        let mut rel = AttributeSet::<RelativeAxisType>::new();
        rel.insert(RelativeAxisType::REL_X);
        rel.insert(RelativeAxisType::REL_Y);
        rel.insert(RelativeAxisType::REL_WHEEL);

        let dev = VirtualDeviceBuilder::new()?
            .name("OpenWASD Virtual Keyboard & Mouse")
            .with_keys(&keys)?
            .with_relative_axes(&rel)?
            .build()?;
        Ok(dev)
    }
}

impl PlatformBackend for LinuxBackend {
    fn system_health(&self) -> SystemHealth {
        let uinput_ok = Self::uinput_writable();
        let mut warnings = Vec::new();
        let mut setup_steps = Vec::new();
        if !uinput_ok {
            warnings.push(
                "Current user cannot write to /dev/uinput. Virtual controller creation requires uinput permissions."
                    .into(),
            );
            setup_steps.push(
                "Run: sudo cp scripts/99-openwasd.rules /etc/udev/rules.d/ && sudo udevadm control --reload-rules && sudo usermod -aG input $USER"
                    .into(),
            );
        } else {
            setup_steps.push("/dev/uinput is writable — native Linux virtual Xbox 360, DS4, and KB/Mouse emulation ready!".into());
        }

        SystemHealth {
            os: "linux".into(),
            virtual_gamepad_available: uinput_ok,
            virtual_gamepad_driver: "Linux kernel uinput (built-in)".into(),
            device_hiding_available: true,
            device_hiding_driver: "Linux evdev EVIOCGRAB (built-in)".into(),
            keyboard_mouse_available: uinput_ok,
            warnings,
            setup_steps,
        }
    }

    fn list_physical_devices(&mut self) -> Vec<DeviceInfo> {
        let mut devices = Vec::new();
        for (path, dev) in evdev::enumerate() {
            let name_raw = dev.name().unwrap_or("");
            if name_raw.starts_with("OpenWASD ") {
                continue;
            }
            let is_gamepad = dev.supported_keys().map_or(false, |k| {
                k.contains(Key::BTN_SOUTH)
                    || k.contains(Key::BTN_TRIGGER)
                    || k.contains(Key::BTN_THUMBL)
            });
            if !is_gamepad {
                continue;
            }
            let id_info = dev.input_id();
            let vid = id_info.vendor();
            let pid = id_info.product();
            let kind = identify_controller(vid, pid, Some(name_raw));
            let conn = match id_info.bus_type() {
                BusType::BUS_BLUETOOTH => ConnectionType::Bluetooth,
                BusType::BUS_USB => ConnectionType::Usb,
                _ => ConnectionType::Unknown,
            };

            devices.push(DeviceInfo {
                id: format!("evdev:{}", path.display()),
                name: friendly_name(vid, pid, Some(name_raw)),
                vendor_id: vid,
                product_id: pid,
                kind,
                connection: conn,
                connected: true,
                is_simulated: false,
                battery_percent: None,
            });
        }
        devices
    }

    fn poll_device(&mut self, device_id: &str) -> Option<ControllerInputState> {
        let path_str = device_id.strip_prefix("evdev:")?;
        if !self.open_devices.contains_key(device_id) {
            let dev = Device::open(PathBuf::from(path_str)).ok()?;
            unsafe {
                let fd = dev.as_raw_fd();
                let flags = libc::fcntl(fd, libc::F_GETFL);
                if flags >= 0 {
                    libc::fcntl(fd, libc::F_SETFL, flags | libc::O_NONBLOCK);
                }
            }
            let mut abs_ranges = HashMap::new();
            if let Ok(abs_state) = dev.get_abs_state() {
                for axis in [
                    AbsoluteAxisType::ABS_X,
                    AbsoluteAxisType::ABS_Y,
                    AbsoluteAxisType::ABS_RX,
                    AbsoluteAxisType::ABS_RY,
                    AbsoluteAxisType::ABS_Z,
                    AbsoluteAxisType::ABS_RZ,
                    AbsoluteAxisType::ABS_HAT0X,
                    AbsoluteAxisType::ABS_HAT0Y,
                ] {
                    let info = abs_state[axis.0 as usize];
                    if info.maximum > info.minimum {
                        abs_ranges.insert(axis.0, (info.minimum, info.maximum));
                    }
                }
            }
            self.open_devices.insert(
                device_id.to_string(),
                OpenEvdev {
                    device: dev,
                    grabbed: false,
                    state: ControllerInputState::default(),
                    abs_ranges,
                },
            );
        }

        let open = self.open_devices.get_mut(device_id)?;
        if let Ok(events) = open.device.fetch_events() {
            for ev in events {
                match ev.event_type() {
                    EventType::KEY => {
                        let pressed = ev.value() != 0;
                        if let Some(btn) = evdev_key_to_logical(Key::new(ev.code())) {
                            open.state.set_button(btn, pressed);
                        }
                    }
                    EventType::ABSOLUTE => {
                        let axis = AbsoluteAxisType(ev.code());
                        let (min, max) = open
                            .abs_ranges
                            .get(&axis.0)
                            .copied()
                            .unwrap_or((-32768, 32767));
                        let span = (max - min).max(1) as f32;
                        let norm_01 = ((ev.value() - min) as f32 / span).clamp(0.0, 1.0);
                        let norm_signed = (norm_01 * 2.0 - 1.0).clamp(-1.0, 1.0);
                        match axis {
                            AbsoluteAxisType::ABS_X => open.state.left_stick_x = norm_signed,
                            AbsoluteAxisType::ABS_Y => open.state.left_stick_y = -norm_signed,
                            AbsoluteAxisType::ABS_RX => open.state.right_stick_x = norm_signed,
                            AbsoluteAxisType::ABS_RY => open.state.right_stick_y = -norm_signed,
                            AbsoluteAxisType::ABS_Z => open.state.left_trigger = norm_01,
                            AbsoluteAxisType::ABS_RZ => open.state.right_trigger = norm_01,
                            AbsoluteAxisType::ABS_HAT0X => {
                                open.state.set_button(LogicalButton::DpadLeft, ev.value() < 0);
                                open.state.set_button(LogicalButton::DpadRight, ev.value() > 0);
                            }
                            AbsoluteAxisType::ABS_HAT0Y => {
                                open.state.set_button(LogicalButton::DpadUp, ev.value() < 0);
                                open.state.set_button(LogicalButton::DpadDown, ev.value() > 0);
                            }
                            _ => {}
                        }
                    }
                    _ => {}
                }
            }
        }
        Some(open.state.clone())
    }

    fn start_virtual_output(
        &mut self,
        target: VirtualTargetType,
        hide_device_id: Option<&str>,
    ) -> Result<()> {
        self.stop_virtual_output();

        // Grab physical device exclusively if requested to prevent double input
        if let Some(dev_id) = hide_device_id {
            if let Some(open) = self.open_devices.get_mut(dev_id) {
                match open.device.grab() {
                    Ok(()) => {
                        open.grabbed = true;
                        info!("Exclusively grabbed {dev_id} via EVIOCGRAB");
                    }
                    Err(e) => warn!("Could not EVIOCGRAB {dev_id}: {e}"),
                }
            }
        }

        if !Self::uinput_writable() {
            return Err(anyhow!(
                "/dev/uinput is not writable. Install scripts/99-openwasd.rules or run with uinput permissions."
            ));
        }

        if matches!(
            target,
            VirtualTargetType::Xbox360
                | VirtualTargetType::DualShock4
                | VirtualTargetType::HybridXboxKbMouse
        ) {
            self.virtual_gamepad = Some(Self::spawn_virtual_gamepad(target)?);
        }
        if matches!(
            target,
            VirtualTargetType::KeyboardMouse | VirtualTargetType::HybridXboxKbMouse
        ) {
            self.virtual_kb_mouse = Some(Self::spawn_virtual_kb_mouse()?);
        }
        Ok(())
    }

    fn emit_output(&mut self, frame: &VirtualOutputFrame) -> Result<()> {
        if let Some(vpad) = self.virtual_gamepad.as_mut() {
            let mut events = Vec::new();
            for &btn in frame.gamepad_buttons.difference(&self.prev_buttons) {
                if let Some(k) = logical_to_evdev_btn(btn) {
                    events.push(InputEvent::new(EventType::KEY, k.0, 1));
                }
            }
            for &btn in self.prev_buttons.difference(&frame.gamepad_buttons) {
                if let Some(k) = logical_to_evdev_btn(btn) {
                    events.push(InputEvent::new(EventType::KEY, k.0, 0));
                }
            }
            events.push(InputEvent::new(
                EventType::ABSOLUTE,
                AbsoluteAxisType::ABS_X.0,
                (frame.left_stick_x.clamp(-1.0, 1.0) * 32767.0) as i32,
            ));
            events.push(InputEvent::new(
                EventType::ABSOLUTE,
                AbsoluteAxisType::ABS_Y.0,
                (-frame.left_stick_y.clamp(-1.0, 1.0) * 32767.0) as i32,
            ));
            events.push(InputEvent::new(
                EventType::ABSOLUTE,
                AbsoluteAxisType::ABS_RX.0,
                (frame.right_stick_x.clamp(-1.0, 1.0) * 32767.0) as i32,
            ));
            events.push(InputEvent::new(
                EventType::ABSOLUTE,
                AbsoluteAxisType::ABS_RY.0,
                (-frame.right_stick_y.clamp(-1.0, 1.0) * 32767.0) as i32,
            ));
            events.push(InputEvent::new(
                EventType::ABSOLUTE,
                AbsoluteAxisType::ABS_Z.0,
                (frame.left_trigger.clamp(0.0, 1.0) * 255.0) as i32,
            ));
            events.push(InputEvent::new(
                EventType::ABSOLUTE,
                AbsoluteAxisType::ABS_RZ.0,
                (frame.right_trigger.clamp(0.0, 1.0) * 255.0) as i32,
            ));
            vpad.emit(&events)?;
        }

        if let Some(vkm) = self.virtual_kb_mouse.as_mut() {
            let mut events = Vec::new();
            for key in frame.held_keys.difference(&self.prev_keys) {
                if let Some(k) = keycode_to_evdev(key) {
                    events.push(InputEvent::new(EventType::KEY, k.0, 1));
                }
            }
            for key in self.prev_keys.difference(&frame.held_keys) {
                if let Some(k) = keycode_to_evdev(key) {
                    events.push(InputEvent::new(EventType::KEY, k.0, 0));
                }
            }
            for mb in frame.held_mouse_buttons.difference(&self.prev_mouse_buttons) {
                events.push(InputEvent::new(EventType::KEY, mouse_btn_to_evdev(*mb).0, 1));
            }
            for mb in self.prev_mouse_buttons.difference(&frame.held_mouse_buttons) {
                events.push(InputEvent::new(EventType::KEY, mouse_btn_to_evdev(*mb).0, 0));
            }
            let dx = frame.mouse_delta_x.round() as i32;
            let dy = frame.mouse_delta_y.round() as i32;
            if dx != 0 {
                events.push(InputEvent::new(EventType::RELATIVE, RelativeAxisType::REL_X.0, dx));
            }
            if dy != 0 {
                events.push(InputEvent::new(EventType::RELATIVE, RelativeAxisType::REL_Y.0, dy));
            }
            if frame.mouse_scroll_y != 0 {
                events.push(InputEvent::new(
                    EventType::RELATIVE,
                    RelativeAxisType::REL_WHEEL.0,
                    frame.mouse_scroll_y,
                ));
            }
            if !events.is_empty() {
                vkm.emit(&events)?;
            }
        }

        self.prev_buttons = frame.gamepad_buttons.clone();
        self.prev_keys = frame.held_keys.clone();
        self.prev_mouse_buttons = frame.held_mouse_buttons.clone();
        Ok(())
    }

    fn stop_virtual_output(&mut self) {
        for open in self.open_devices.values_mut() {
            if open.grabbed {
                let _ = open.device.ungrab();
                open.grabbed = false;
            }
        }
        self.virtual_gamepad = None;
        self.virtual_kb_mouse = None;
        self.prev_buttons.clear();
        self.prev_keys.clear();
        self.prev_mouse_buttons.clear();
    }
}

fn evdev_key_to_logical(k: Key) -> Option<LogicalButton> {
    use LogicalButton::*;
    Some(match k {
        Key::BTN_SOUTH => South,
        Key::BTN_EAST => East,
        Key::BTN_WEST => West,
        Key::BTN_NORTH => North,
        Key::BTN_TL => LeftBumper,
        Key::BTN_TR => RightBumper,
        Key::BTN_TL2 => LeftTriggerBtn,
        Key::BTN_TR2 => RightTriggerBtn,
        Key::BTN_SELECT => Back,
        Key::BTN_START => Start,
        Key::BTN_MODE => Guide,
        Key::BTN_THUMBL => LeftStick,
        Key::BTN_THUMBR => RightStick,
        Key::BTN_DPAD_UP => DpadUp,
        Key::BTN_DPAD_DOWN => DpadDown,
        Key::BTN_DPAD_LEFT => DpadLeft,
        Key::BTN_DPAD_RIGHT => DpadRight,
        Key::BTN_TRIGGER_HAPPY1 => Assistant, // Stadia Assistant on Linux hid-google-stadiaff
        Key::BTN_TRIGGER_HAPPY2 => Capture,   // Stadia Capture on Linux
        Key::BTN_TRIGGER_HAPPY3 => Paddle1,
        Key::BTN_TRIGGER_HAPPY4 => Paddle2,
        _ => return None,
    })
}

fn logical_to_evdev_btn(btn: LogicalButton) -> Option<Key> {
    use LogicalButton::*;
    Some(match btn {
        South => Key::BTN_SOUTH,
        East => Key::BTN_EAST,
        West => Key::BTN_WEST,
        North => Key::BTN_NORTH,
        LeftBumper => Key::BTN_TL,
        RightBumper => Key::BTN_TR,
        Back => Key::BTN_SELECT,
        Start => Key::BTN_START,
        Guide => Key::BTN_MODE,
        LeftStick => Key::BTN_THUMBL,
        RightStick => Key::BTN_THUMBR,
        DpadUp => Key::BTN_DPAD_UP,
        DpadDown => Key::BTN_DPAD_DOWN,
        DpadLeft => Key::BTN_DPAD_LEFT,
        DpadRight => Key::BTN_DPAD_RIGHT,
        _ => return None,
    })
}

fn mouse_btn_to_evdev(mb: MouseButton) -> Key {
    match mb {
        MouseButton::Left => Key::BTN_LEFT,
        MouseButton::Right => Key::BTN_RIGHT,
        MouseButton::Middle => Key::BTN_MIDDLE,
        MouseButton::Back => Key::BTN_SIDE,
        MouseButton::Forward => Key::BTN_EXTRA,
    }
}

fn keycode_to_evdev(key: &KeyCode) -> Option<Key> {
    use KeyCode::*;
    Some(match key {
        A => Key::KEY_A, B => Key::KEY_B, C => Key::KEY_C, D => Key::KEY_D,
        E => Key::KEY_E, F => Key::KEY_F, G => Key::KEY_G, H => Key::KEY_H,
        I => Key::KEY_I, J => Key::KEY_J, K => Key::KEY_K, L => Key::KEY_L,
        M => Key::KEY_M, N => Key::KEY_N, O => Key::KEY_O, P => Key::KEY_P,
        Q => Key::KEY_Q, R => Key::KEY_R, S => Key::KEY_S, T => Key::KEY_T,
        U => Key::KEY_U, V => Key::KEY_V, W => Key::KEY_W, X => Key::KEY_X,
        Y => Key::KEY_Y, Z => Key::KEY_Z,
        Num0 => Key::KEY_0, Num1 => Key::KEY_1, Num2 => Key::KEY_2, Num3 => Key::KEY_3,
        Num4 => Key::KEY_4, Num5 => Key::KEY_5, Num6 => Key::KEY_6, Num7 => Key::KEY_7,
        Num8 => Key::KEY_8, Num9 => Key::KEY_9,
        F1 => Key::KEY_F1, F2 => Key::KEY_F2, F3 => Key::KEY_F3, F4 => Key::KEY_F4,
        F5 => Key::KEY_F5, F6 => Key::KEY_F6, F7 => Key::KEY_F7, F8 => Key::KEY_F8,
        F9 => Key::KEY_F9, F10 => Key::KEY_F10, F11 => Key::KEY_F11, F12 => Key::KEY_F12,
        Space => Key::KEY_SPACE, Enter => Key::KEY_ENTER, Escape => Key::KEY_ESC,
        Tab => Key::KEY_TAB, Backspace => Key::KEY_BACKSPACE, Delete => Key::KEY_DELETE,
        LeftShift => Key::KEY_LEFTSHIFT, RightShift => Key::KEY_RIGHTSHIFT,
        LeftCtrl => Key::KEY_LEFTCTRL, RightCtrl => Key::KEY_RIGHTCTRL,
        LeftAlt => Key::KEY_LEFTALT, RightAlt => Key::KEY_RIGHTALT, Super => Key::KEY_LEFTMETA,
        ArrowUp => Key::KEY_UP, ArrowDown => Key::KEY_DOWN,
        ArrowLeft => Key::KEY_LEFT, ArrowRight => Key::KEY_RIGHT,
        PrintScreen => Key::KEY_SYSRQ, Home => Key::KEY_HOME, End => Key::KEY_END,
        PageUp => Key::KEY_PAGEUP, PageDown => Key::KEY_PAGEDOWN,
        VolumeUp => Key::KEY_VOLUMEUP, VolumeDown => Key::KEY_VOLUMEDOWN,
        VolumeMute => Key::KEY_MUTE, MediaPlayPause => Key::KEY_PLAYPAUSE,
        MediaNext => Key::KEY_NEXTSONG, MediaPrev => Key::KEY_PREVIOUSSONG,
    })
}
