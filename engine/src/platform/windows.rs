use crate::controllers::{
    friendly_name, identify_controller, parse_ds4_hid_report, parse_dualsense_hid_report,
    parse_stadia_hid_report,
};
use crate::model::{
    ConnectionType, ControllerInputState, ControllerKind, DeviceInfo, KeyCode, LogicalButton,
    MouseButton, SystemHealth, VirtualOutputFrame, VirtualTargetType,
};
use crate::platform::PlatformBackend;
use anyhow::{anyhow, Result};
use gilrs::{Axis, Button, Gilrs};
use hidapi::{HidApi, HidDevice};
use std::collections::{BTreeSet, HashMap};
use std::path::Path;
use tracing::{info, warn};
use vigem_client::{Client, TargetId, XButtons, XGamepad, Xbox360Wired};
use windows_sys::Win32::UI::Input::KeyboardAndMouse::{
    SendInput, INPUT, INPUT_0, INPUT_KEYBOARD, INPUT_MOUSE, KEYBDINPUT, KEYEVENTF_KEYUP,
    MOUSEEVENTF_LEFTDOWN, MOUSEEVENTF_LEFTUP, MOUSEEVENTF_MIDDLEDOWN, MOUSEEVENTF_MIDDLEUP,
    MOUSEEVENTF_MOVE, MOUSEEVENTF_RIGHTDOWN, MOUSEEVENTF_RIGHTUP, MOUSEEVENTF_WHEEL, MOUSEINPUT,
    VIRTUAL_KEY, VK_BACK, VK_CONTROL, VK_DELETE, VK_DOWN, VK_END, VK_ESCAPE, VK_F1, VK_F10,
    VK_F11, VK_F12, VK_F2, VK_F3, VK_F4, VK_F5, VK_F6, VK_F7, VK_F8, VK_F9, VK_HOME, VK_LCONTROL,
    VK_LEFT, VK_LMENU, VK_LSHIFT, VK_LWIN, VK_MEDIA_NEXT_TRACK, VK_MEDIA_PLAY_PAUSE,
    VK_MEDIA_PREV_TRACK, VK_NEXT, VK_PRIOR, VK_RCONTROL, VK_RETURN, VK_RIGHT, VK_RMENU, VK_RSHIFT,
    VK_SNAPSHOT, VK_SPACE, VK_TAB, VK_UP, VK_VOLUME_DOWN, VK_VOLUME_MUTE, VK_VOLUME_UP,
};

enum ActiveVirtualPad {
    Xbox360(Xbox360Wired<Client>),
    None,
}

struct OpenHidController {
    device: HidDevice,
    kind: ControllerKind,
    last_state: ControllerInputState,
}

/// Native Windows backend:
/// - Input: Direct `hidapi` (full Stadia USB & Bluetooth HID, DualSense, DualShock 4) + `gilrs` universal fallback
/// - Virtual Gamepad: ViGEmBus (`vigem-client` Xbox 360 Wired & DualShock 4 Wired)
/// - Virtual Keyboard & Mouse: Win32 `SendInput`
/// - Double-input hiding guidance: Nefarius HidHide
pub struct WindowsBackend {
    hid_api: Option<HidApi>,
    gilrs: Option<Gilrs>,
    open_hid: HashMap<String, OpenHidController>,
    gilrs_states: HashMap<String, ControllerInputState>,
    virtual_pad: ActiveVirtualPad,
    target_type: VirtualTargetType,
    prev_keys: BTreeSet<KeyCode>,
    prev_mouse_buttons: BTreeSet<MouseButton>,
}

impl WindowsBackend {
    pub fn new() -> Self {
        let hid_api = match HidApi::new() {
            Ok(api) => Some(api),
            Err(e) => {
                warn!("HIDAPI init failed on Windows: {e}");
                None
            }
        };
        let gilrs = match Gilrs::new() {
            Ok(g) => Some(g),
            Err(e) => {
                warn!("gilrs init failed on Windows: {e}");
                None
            }
        };
        Self {
            hid_api,
            gilrs,
            open_hid: HashMap::new(),
            gilrs_states: HashMap::new(),
            virtual_pad: ActiveVirtualPad::None,
            target_type: VirtualTargetType::Xbox360,
            prev_keys: BTreeSet::new(),
            prev_mouse_buttons: BTreeSet::new(),
        }
    }

    fn is_vigem_installed(&self) -> bool {
        Client::connect().is_ok()
    }

    fn is_hidhide_installed(&self) -> bool {
        Path::new(r"C:\Program Files\Nefarius Software Solutions\HidHide\x64\HidHideCLI.exe")
            .exists()
            || Path::new(r"C:\Program Files\Nefarius Software Solutions\HidHide\HidHideClient.exe")
                .exists()
    }
}

impl PlatformBackend for WindowsBackend {
    fn system_health(&self) -> SystemHealth {
        let vigem_ok = self.is_vigem_installed();
        let hidhide_ok = self.is_hidhide_installed();
        let mut warnings = Vec::new();
        let mut setup_steps = Vec::new();

        if !vigem_ok {
            warnings.push(
                "ViGEmBus driver is not installed. Required to emulate Virtual Xbox 360 & DualShock 4 controllers on Windows."
                    .into(),
            );
            setup_steps.push(
                "1. Install ViGEmBus (free, open-source): https://github.com/nefarius/ViGEmBus/releases/latest"
                    .into(),
            );
        }
        if !hidhide_ok {
            warnings.push(
                "HidHide driver not detected (recommended to prevent double input when remapping Bluetooth/USB controllers like Google Stadia)."
                    .into(),
            );
            setup_steps.push(
                "2. Install HidHide (free, open-source): https://github.com/nefarius/HidHide/releases/latest — add openwasd-engine.exe under Applications and check your physical controller under Devices."
                    .into(),
            );
        }
        if vigem_ok && hidhide_ok {
            setup_steps.push("All Windows virtual controller drivers are ready!".into());
        }

        SystemHealth {
            os: "windows".into(),
            virtual_gamepad_available: vigem_ok,
            virtual_gamepad_driver: "ViGEmBus (Xbox 360 / DualShock 4)".into(),
            device_hiding_available: hidhide_ok,
            device_hiding_driver: "HidHide (Nefarius)".into(),
            keyboard_mouse_available: true,
            warnings,
            setup_steps,
        }
    }

    fn list_physical_devices(&mut self) -> Vec<DeviceInfo> {
        let mut devices = Vec::new();
        let mut seen_hid_vid_pid = BTreeSet::new();
        let mut seen_paths = BTreeSet::new();
        let mut active_hid_ids = BTreeSet::new();
        let mut active_gilrs_ids = BTreeSet::new();
        let has_virtual_x360 = matches!(self.virtual_pad, ActiveVirtualPad::Xbox360(_));

        if let Some(api) = self.hid_api.as_mut() {
            let _ = api.refresh_devices();
            for info in api.device_list() {
                // Strictly select Generic Desktop (0x01) Gamepad (0x05) or Joystick (0x04)
                // so composite pads like Google Stadia don't duplicate their audio/vendor interfaces.
                let is_gamepad = info.usage_page() == 0x01
                    && (info.usage() == 0x05 || info.usage() == 0x04);
                if !is_gamepad {
                    continue;
                }

                // Skip our own virtual ViGEmBus Xbox 360 pad (VID 045E / PID 028E) when active
                if has_virtual_x360 && info.vendor_id() == 0x045E && info.product_id() == 0x028E {
                    continue;
                }

                let path = info.path().to_string_lossy().to_string();
                if !seen_paths.insert(path.clone()) {
                    continue;
                }

                let path_lower = path.to_ascii_lowercase();
                let is_bt = matches!(info.bus_type(), hidapi::BusType::Bluetooth)
                    || path_lower.contains("00001812") // Windows Bluetooth LE HOGP (Google Stadia BT!)
                    || path_lower.contains("00001124") // Windows Classic Bluetooth HID
                    || path_lower.contains("bthle")
                    || path_lower.contains("bthenum")
                    || path_lower.contains("bluetooth");

                let connection = if is_bt {
                    ConnectionType::Bluetooth
                } else {
                    ConnectionType::Usb
                };

                let vid = info.vendor_id();
                let pid = info.product_id();
                let kind = identify_controller(vid, pid, info.product_string());
                let name = friendly_name(vid, pid, info.product_string());
                let id = format!("hid:{}", path);

                // Proactively open newly detected HID devices so powered-off Windows Bluetooth LE
                // ghost entries (which still appear in SetupDi briefly but fail CreateFile) are filtered out.
                if !self.open_hid.contains_key(&id) {
                    match info.open_device(api) {
                        Ok(dev) => {
                            let _ = dev.set_blocking_mode(false);
                            info!(
                                "Opened HID controller {:04X}:{:04X} ({:?}) via {:?} at {}",
                                vid, pid, kind, connection, path
                            );
                            self.open_hid.insert(
                                id.clone(),
                                OpenHidController {
                                    device: dev,
                                    kind,
                                    last_state: ControllerInputState::default(),
                                },
                            );
                        }
                        Err(e) => {
                            warn!("Skipping unreachable HID device {:04X}:{:04X} ({path}): {e}", vid, pid);
                            continue;
                        }
                    }
                }

                active_hid_ids.insert(id.clone());
                seen_hid_vid_pid.insert((vid, pid));
                devices.push(DeviceInfo {
                    id,
                    name,
                    vendor_id: vid,
                    product_id: pid,
                    kind,
                    connection,
                    connected: true,
                    is_simulated: false,
                    battery_percent: None,
                });
            }
        }

        // Drop any stale HID handles whose device disappeared from Windows PnP
        self.open_hid.retain(|id, _| active_hid_ids.contains(id));

        // Also include controllers exposed via XInput / WGI / DirectInput through gilrs
        if let Some(gilrs) = self.gilrs.as_mut() {
            while let Some(_ev) = gilrs.next_event() {}
            for (gid, gp) in gilrs.gamepads() {
                if !gp.is_connected() {
                    continue;
                }
                let vid = gp.vendor_id().unwrap_or(0);
                let pid = gp.product_id().unwrap_or(0);
                // Avoid listing our own active ViGEmBus Virtual Xbox 360 output as an input device
                if has_virtual_x360
                    && ((vid == 0x045E && pid == 0x028E)
                        || gp.name().to_ascii_lowercase().contains("xbox 360"))
                {
                    continue;
                }
                if vid != 0 && seen_hid_vid_pid.contains(&(vid, pid)) {
                    continue;
                }
                let kind = identify_controller(vid, pid, Some(gp.name()));
                let id = format!("gilrs:{}", usize::from(gid));
                active_gilrs_ids.insert(id.clone());
                devices.push(DeviceInfo {
                    id,
                    name: friendly_name(vid, pid, Some(gp.name())),
                    vendor_id: vid,
                    product_id: pid,
                    kind,
                    connection: ConnectionType::Unknown,
                    connected: true,
                    is_simulated: false,
                    battery_percent: None,
                });
            }
        }

        self.gilrs_states
            .retain(|id, _| active_gilrs_ids.contains(id));

        devices
    }

    fn poll_device(&mut self, device_id: &str) -> Option<ControllerInputState> {
        if let Some(path) = device_id.strip_prefix("hid:") {
            if !self.open_hid.contains_key(device_id) {
                if let Some(api) = self.hid_api.as_mut() {
                    let _ = api.refresh_devices();
                    let api: &HidApi = api;
                    if let Some(dev_info) = api
                        .device_list()
                        .find(|d| d.path().to_string_lossy() == path)
                    {
                        match dev_info.open_device(api) {
                            Ok(dev) => {
                                let _ = dev.set_blocking_mode(false);
                                let kind = identify_controller(
                                    dev_info.vendor_id(),
                                    dev_info.product_id(),
                                    dev_info.product_string(),
                                );
                                info!(
                                    "Opened HID controller {:04X}:{:04X} ({:?}) at {}",
                                    dev_info.vendor_id(),
                                    dev_info.product_id(),
                                    kind,
                                    path
                                );
                                self.open_hid.insert(
                                    device_id.to_string(),
                                    OpenHidController {
                                        device: dev,
                                        kind,
                                        last_state: ControllerInputState::default(),
                                    },
                                );
                            }
                            Err(e) => {
                                warn!("Failed to open HID controller {path}: {e}");
                                return None;
                            }
                        }
                    } else {
                        return None;
                    }
                }
            }

            let mut disconnected = false;
            let result = if let Some(open) = self.open_hid.get_mut(device_id) {
                let mut buf = [0u8; 64];
                loop {
                    match open.device.read(&mut buf) {
                        Ok(0) => break,
                        Ok(n) => {
                            let parsed = match open.kind {
                                ControllerKind::GoogleStadia => parse_stadia_hid_report(&buf[..n]),
                                ControllerKind::DualShock4 => parse_ds4_hid_report(&buf[..n]),
                                ControllerKind::DualSense => parse_dualsense_hid_report(&buf[..n]),
                                _ => parse_stadia_hid_report(&buf[..n])
                                    .or_else(|| parse_ds4_hid_report(&buf[..n]))
                                    .or_else(|| parse_dualsense_hid_report(&buf[..n])),
                            };
                            if let Some(state) = parsed {
                                open.last_state = state;
                            }
                        }
                        Err(_) => {
                            disconnected = true;
                            break;
                        }
                    }
                }
                Some(open.last_state.clone())
            } else {
                None
            };

            if disconnected {
                warn!("HID controller disconnected: {device_id}");
                self.open_hid.remove(device_id);
                return None;
            }
            return result;
        }

        if let Some(gid_str) = device_id.strip_prefix("gilrs:") {
            let target_idx: usize = gid_str.parse().ok()?;
            if let Some(gilrs) = self.gilrs.as_mut() {
                while let Some(_ev) = gilrs.next_event() {}
                for (gid, gp) in gilrs.gamepads() {
                    if usize::from(gid) == target_idx {
                        if !gp.is_connected() {
                            self.gilrs_states.remove(device_id);
                            return None;
                        }
                        let mut st = ControllerInputState::default();
                        let map = [
                            (Button::South, LogicalButton::South),
                            (Button::East, LogicalButton::East),
                            (Button::West, LogicalButton::West),
                            (Button::North, LogicalButton::North),
                            (Button::LeftTrigger, LogicalButton::LeftBumper),
                            (Button::RightTrigger, LogicalButton::RightBumper),
                            (Button::Select, LogicalButton::Back),
                            (Button::Start, LogicalButton::Start),
                            (Button::Mode, LogicalButton::Guide),
                            (Button::LeftThumb, LogicalButton::LeftStick),
                            (Button::RightThumb, LogicalButton::RightStick),
                            (Button::DPadUp, LogicalButton::DpadUp),
                            (Button::DPadDown, LogicalButton::DpadDown),
                            (Button::DPadLeft, LogicalButton::DpadLeft),
                            (Button::DPadRight, LogicalButton::DpadRight),
                        ];
                        for (gbtn, lbtn) in map {
                            if gp.is_pressed(gbtn) {
                                st.set_button(lbtn, true);
                            }
                        }
                        st.left_stick_x = gp.value(Axis::LeftStickX);
                        st.left_stick_y = gp.value(Axis::LeftStickY);
                        st.right_stick_x = gp.value(Axis::RightStickX);
                        st.right_stick_y = gp.value(Axis::RightStickY);
                        st.left_trigger = gp
                            .button_data(Button::LeftTrigger2)
                            .map(|d| d.value())
                            .unwrap_or(0.0);
                        st.right_trigger = gp
                            .button_data(Button::RightTrigger2)
                            .map(|d| d.value())
                            .unwrap_or(0.0);
                        self.gilrs_states.insert(device_id.to_string(), st.clone());
                        return Some(st);
                    }
                }
            }
            self.gilrs_states.remove(device_id);
            return None;
        }

        None
    }

    fn start_virtual_output(
        &mut self,
        target: VirtualTargetType,
        _hide_device_id: Option<&str>,
    ) -> Result<()> {
        self.stop_virtual_output();
        self.target_type = target;

        match target {
            VirtualTargetType::Xbox360 | VirtualTargetType::DualShock4 => {
                if matches!(target, VirtualTargetType::DualShock4) {
                    warn!("vigem-client 0.1.x DualShock4 output is experimental; emulating Virtual Xbox 360 via ViGEmBus.");
                }
                let client = Client::connect().map_err(|e| {
                    anyhow!(
                        "Could not connect to ViGEmBus driver ({e:?}). Install ViGEmBus from https://github.com/nefarius/ViGEmBus/releases"
                    )
                })?;
                let mut x360 = Xbox360Wired::new(client, TargetId::XBOX360_WIRED);
                x360.plugin().map_err(|e| anyhow!("ViGEmBus plugin failed: {e:?}"))?;
                x360.wait_ready().map_err(|e| anyhow!("ViGEmBus wait_ready failed: {e:?}"))?;
                info!("Plugged in Virtual Xbox 360 controller via ViGEmBus");
                self.virtual_pad = ActiveVirtualPad::Xbox360(x360);
            }
            VirtualTargetType::KeyboardMouse => {
                self.virtual_pad = ActiveVirtualPad::None;
            }
        }
        Ok(())
    }

    fn emit_output(&mut self, frame: &VirtualOutputFrame) -> Result<()> {
        // 1. Virtual Gamepad via ViGEmBus
        match &mut self.virtual_pad {
            ActiveVirtualPad::Xbox360(x360) => {
                let mut raw_buttons: u16 = 0;
                let has = |b: LogicalButton| frame.gamepad_buttons.contains(&b);
                if has(LogicalButton::DpadUp) { raw_buttons |= XButtons::UP; }
                if has(LogicalButton::DpadDown) { raw_buttons |= XButtons::DOWN; }
                if has(LogicalButton::DpadLeft) { raw_buttons |= XButtons::LEFT; }
                if has(LogicalButton::DpadRight) { raw_buttons |= XButtons::RIGHT; }
                if has(LogicalButton::Start) { raw_buttons |= XButtons::START; }
                if has(LogicalButton::Back) { raw_buttons |= XButtons::BACK; }
                if has(LogicalButton::LeftStick) { raw_buttons |= XButtons::LTHUMB; }
                if has(LogicalButton::RightStick) { raw_buttons |= XButtons::RTHUMB; }
                if has(LogicalButton::LeftBumper) { raw_buttons |= XButtons::LB; }
                if has(LogicalButton::RightBumper) { raw_buttons |= XButtons::RB; }
                if has(LogicalButton::Guide) { raw_buttons |= XButtons::GUIDE; }
                if has(LogicalButton::South) { raw_buttons |= XButtons::A; }
                if has(LogicalButton::East) { raw_buttons |= XButtons::B; }
                if has(LogicalButton::West) { raw_buttons |= XButtons::X; }
                if has(LogicalButton::North) { raw_buttons |= XButtons::Y; }

                let gp = XGamepad {
                    buttons: XButtons { raw: raw_buttons },
                    left_trigger: (frame.left_trigger.clamp(0.0, 1.0) * 255.0) as u8,
                    right_trigger: (frame.right_trigger.clamp(0.0, 1.0) * 255.0) as u8,
                    thumb_lx: (frame.left_stick_x.clamp(-1.0, 1.0) * 32767.0) as i16,
                    thumb_ly: (frame.left_stick_y.clamp(-1.0, 1.0) * 32767.0) as i16,
                    thumb_rx: (frame.right_stick_x.clamp(-1.0, 1.0) * 32767.0) as i16,
                    thumb_ry: (frame.right_stick_y.clamp(-1.0, 1.0) * 32767.0) as i16,
                };
                x360.update(&gp).map_err(|e| anyhow!("ViGEm Xbox360 update error: {e:?}"))?;
            }
            ActiveVirtualPad::None => {}
        }

        // 2. Virtual Keyboard & Mouse via Win32 SendInput (diffed to avoid key-repeat storms)
        let mut inputs: Vec<INPUT> = Vec::new();
        for key in frame.held_keys.difference(&self.prev_keys) {
            if let Some(vk) = keycode_to_vk(key) {
                inputs.push(make_key_input(vk, false));
            }
        }
        for key in self.prev_keys.difference(&frame.held_keys) {
            if let Some(vk) = keycode_to_vk(key) {
                inputs.push(make_key_input(vk, true));
            }
        }
        for mb in frame.held_mouse_buttons.difference(&self.prev_mouse_buttons) {
            inputs.push(make_mouse_btn_input(*mb, true));
        }
        for mb in self.prev_mouse_buttons.difference(&frame.held_mouse_buttons) {
            inputs.push(make_mouse_btn_input(*mb, false));
        }
        let dx = frame.mouse_delta_x.round() as i32;
        let dy = frame.mouse_delta_y.round() as i32;
        if dx != 0 || dy != 0 {
            inputs.push(make_mouse_move_input(dx, dy));
        }
        if frame.mouse_scroll_y != 0 {
            inputs.push(make_mouse_wheel_input(frame.mouse_scroll_y * 120));
        }

        if !inputs.is_empty() {
            unsafe {
                SendInput(
                    inputs.len() as u32,
                    inputs.as_ptr(),
                    std::mem::size_of::<INPUT>() as i32,
                );
            }
        }

        self.prev_keys = frame.held_keys.clone();
        self.prev_mouse_buttons = frame.held_mouse_buttons.clone();
        Ok(())
    }

    fn stop_virtual_output(&mut self) {
        // Release any held keys/mouse buttons cleanly
        let mut release: Vec<INPUT> = Vec::new();
        for key in &self.prev_keys {
            if let Some(vk) = keycode_to_vk(key) {
                release.push(make_key_input(vk, true));
            }
        }
        for mb in &self.prev_mouse_buttons {
            release.push(make_mouse_btn_input(*mb, false));
        }
        if !release.is_empty() {
            unsafe {
                SendInput(
                    release.len() as u32,
                    release.as_ptr(),
                    std::mem::size_of::<INPUT>() as i32,
                );
            }
        }
        self.prev_keys.clear();
        self.prev_mouse_buttons.clear();

        // Neutralize axes/buttons and explicitly unplug the ViGEmBus target so Windows
        // immediately sees the virtual Xbox 360 controller disconnect.
        if let ActiveVirtualPad::Xbox360(mut x360) =
            std::mem::replace(&mut self.virtual_pad, ActiveVirtualPad::None)
        {
            let _ = x360.update(&XGamepad::default());
            let _ = x360.unplug();
            info!("Unplugged Virtual Xbox 360 controller via ViGEmBus");
        }

        for open in self.open_hid.values_mut() {
            open.last_state = ControllerInputState::default();
        }
        self.gilrs_states.clear();
    }
}

fn make_key_input(vk: VIRTUAL_KEY, key_up: bool) -> INPUT {
    INPUT {
        r#type: INPUT_KEYBOARD,
        Anonymous: INPUT_0 {
            ki: KEYBDINPUT {
                wVk: vk,
                wScan: 0,
                dwFlags: if key_up { KEYEVENTF_KEYUP } else { 0 },
                time: 0,
                dwExtraInfo: 0,
            },
        },
    }
}

fn make_mouse_btn_input(btn: MouseButton, down: bool) -> INPUT {
    let flag = match (btn, down) {
        (MouseButton::Left, true) => MOUSEEVENTF_LEFTDOWN,
        (MouseButton::Left, false) => MOUSEEVENTF_LEFTUP,
        (MouseButton::Right, true) => MOUSEEVENTF_RIGHTDOWN,
        (MouseButton::Right, false) => MOUSEEVENTF_RIGHTUP,
        (MouseButton::Middle, true) => MOUSEEVENTF_MIDDLEDOWN,
        (MouseButton::Middle, false) => MOUSEEVENTF_MIDDLEUP,
        _ => MOUSEEVENTF_LEFTUP,
    };
    INPUT {
        r#type: INPUT_MOUSE,
        Anonymous: INPUT_0 {
            mi: MOUSEINPUT {
                dx: 0,
                dy: 0,
                mouseData: 0,
                dwFlags: flag,
                time: 0,
                dwExtraInfo: 0,
            },
        },
    }
}

fn make_mouse_move_input(dx: i32, dy: i32) -> INPUT {
    INPUT {
        r#type: INPUT_MOUSE,
        Anonymous: INPUT_0 {
            mi: MOUSEINPUT {
                dx,
                dy,
                mouseData: 0,
                dwFlags: MOUSEEVENTF_MOVE,
                time: 0,
                dwExtraInfo: 0,
            },
        },
    }
}

fn make_mouse_wheel_input(delta: i32) -> INPUT {
    INPUT {
        r#type: INPUT_MOUSE,
        Anonymous: INPUT_0 {
            mi: MOUSEINPUT {
                dx: 0,
                dy: 0,
                mouseData: delta as u32,
                dwFlags: MOUSEEVENTF_WHEEL,
                time: 0,
                dwExtraInfo: 0,
            },
        },
    }
}

fn keycode_to_vk(key: &KeyCode) -> Option<VIRTUAL_KEY> {
    use KeyCode::*;
    let vk: u16 = match key {
        A => 0x41, B => 0x42, C => 0x43, D => 0x44, E => 0x45, F => 0x46, G => 0x47,
        H => 0x48, I => 0x49, J => 0x4A, K => 0x4B, L => 0x4C, M => 0x4D, N => 0x4E,
        O => 0x4F, P => 0x50, Q => 0x51, R => 0x52, S => 0x53, T => 0x54, U => 0x55,
        V => 0x56, W => 0x57, X => 0x58, Y => 0x59, Z => 0x5A,
        Num0 => 0x30, Num1 => 0x31, Num2 => 0x32, Num3 => 0x33, Num4 => 0x34,
        Num5 => 0x35, Num6 => 0x36, Num7 => 0x37, Num8 => 0x38, Num9 => 0x39,
        F1 => VK_F1, F2 => VK_F2, F3 => VK_F3, F4 => VK_F4, F5 => VK_F5, F6 => VK_F6,
        F7 => VK_F7, F8 => VK_F8, F9 => VK_F9, F10 => VK_F10, F11 => VK_F11, F12 => VK_F12,
        Space => VK_SPACE, Enter => VK_RETURN, Escape => VK_ESCAPE, Tab => VK_TAB,
        Backspace => VK_BACK, Delete => VK_DELETE,
        LeftShift => VK_LSHIFT, RightShift => VK_RSHIFT,
        LeftCtrl => VK_LCONTROL, RightCtrl => VK_RCONTROL,
        LeftAlt => VK_LMENU, RightAlt => VK_RMENU, Super => VK_LWIN,
        ArrowUp => VK_UP, ArrowDown => VK_DOWN, ArrowLeft => VK_LEFT, ArrowRight => VK_RIGHT,
        PrintScreen => VK_SNAPSHOT, Home => VK_HOME, End => VK_END,
        PageUp => VK_PRIOR, PageDown => VK_NEXT,
        VolumeUp => VK_VOLUME_UP, VolumeDown => VK_VOLUME_DOWN, VolumeMute => VK_VOLUME_MUTE,
        MediaPlayPause => VK_MEDIA_PLAY_PAUSE, MediaNext => VK_MEDIA_NEXT_TRACK,
        MediaPrev => VK_MEDIA_PREV_TRACK,
    };
    let _ = VK_CONTROL;
    Some(vk)
}
