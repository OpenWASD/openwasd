use crate::controllers::{
    friendly_name, identify_controller, parse_ds4_hid_report, parse_dualsense_hid_report,
    parse_stadia_hid_report,
};
use crate::model::{
    ConnectionType, ControllerInputState, ControllerKind, DeviceInfo, KeyCode, MouseButton,
    SystemHealth, VirtualOutputFrame, VirtualTargetType,
};
use crate::platform::PlatformBackend;
use anyhow::Result;
use core_graphics::event::{
    CGEvent, CGEventTapLocation, CGEventType, CGMouseButton, EventField,
};
use core_graphics::event_source::{CGEventSource, CGEventSourceStateID};
use core_graphics::geometry::CGPoint;
use hidapi::{HidApi, HidDevice};
use std::collections::{BTreeSet, HashMap};
use tracing::warn;

struct OpenMacHid {
    device: HidDevice,
    kind: ControllerKind,
    last_state: ControllerInputState,
}

/// Native macOS backend:
/// - Input: IOKit HID via `hidapi` (Google Stadia USB & Bluetooth, DualSense, DualShock 4, generic HID)
/// - Keyboard & Mouse output: CoreGraphics `CGEvent`
/// - Virtual Gamepad note: macOS requires a signed DriverKit virtual HID extension (e.g. Karabiner VirtualHIDDevice)
pub struct MacOsBackend {
    hid_api: Option<HidApi>,
    open_hid: HashMap<String, OpenMacHid>,
    prev_keys: BTreeSet<KeyCode>,
    prev_mouse_buttons: BTreeSet<MouseButton>,
    cursor_x: f64,
    cursor_y: f64,
}

impl MacOsBackend {
    pub fn new() -> Self {
        let hid_api = HidApi::new().ok();
        Self {
            hid_api,
            open_hid: HashMap::new(),
            prev_keys: BTreeSet::new(),
            prev_mouse_buttons: BTreeSet::new(),
            cursor_x: 640.0,
            cursor_y: 400.0,
        }
    }
}

impl PlatformBackend for MacOsBackend {
    fn system_health(&self) -> SystemHealth {
        SystemHealth {
            os: "macos".into(),
            virtual_gamepad_available: false,
            virtual_gamepad_driver: "DriverKit VirtualHIDDevice (optional extension)".into(),
            device_hiding_available: false,
            device_hiding_driver: "IOKit Exclusive Seize".into(),
            keyboard_mouse_available: true,
            warnings: vec![
                "macOS supports Keyboard & Mouse remapping natively via Accessibility permissions. Virtual Xbox 360/DS4 gamepads on macOS require an Apple-signed DriverKit extension.".into(),
            ],
            setup_steps: vec![
                "Grant Accessibility & Input Monitoring permissions to OpenWASD in System Settings → Privacy & Security.".into(),
            ],
        }
    }

    fn list_physical_devices(&mut self) -> Vec<DeviceInfo> {
        let mut devices = Vec::new();
        if let Some(api) = self.hid_api.as_mut() {
            let _ = api.refresh_devices();
            for info in api.device_list() {
                let is_gamepad = info.usage_page() == 0x01
                    && (info.usage() == 0x05 || info.usage() == 0x04);
                if !is_gamepad {
                    continue;
                }
                let path = info.path().to_string_lossy().to_string();
                let kind = identify_controller(
                    info.vendor_id(),
                    info.product_id(),
                    info.product_string(),
                );
                let connection = match info.bus_type() {
                    hidapi::BusType::Bluetooth => ConnectionType::Bluetooth,
                    hidapi::BusType::Usb => ConnectionType::Usb,
                    _ => ConnectionType::Unknown,
                };
                devices.push(DeviceInfo {
                    id: format!("hid:{path}"),
                    name: friendly_name(info.vendor_id(), info.product_id(), info.product_string()),
                    vendor_id: info.vendor_id(),
                    product_id: info.product_id(),
                    kind,
                    connection,
                    connected: true,
                    is_simulated: false,
                    battery_percent: None,
                });
            }
        }
        devices
    }

    fn poll_device(&mut self, device_id: &str) -> Option<ControllerInputState> {
        let path = device_id.strip_prefix("hid:")?;
        if !self.open_hid.contains_key(device_id) {
            if let Some(api) = self.hid_api.as_ref() {
                if let Some(info) = api
                    .device_list()
                    .find(|d| d.path().to_string_lossy() == path)
                {
                    if let Ok(dev) = info.open_device(api) {
                        let _ = dev.set_blocking_mode(false);
                        let kind = identify_controller(
                            info.vendor_id(),
                            info.product_id(),
                            info.product_string(),
                        );
                        self.open_hid.insert(
                            device_id.to_string(),
                            OpenMacHid {
                                device: dev,
                                kind,
                                last_state: ControllerInputState::default(),
                            },
                        );
                    }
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
                        if let Some(st) = parsed {
                            open.last_state = st;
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
            self.open_hid.remove(device_id);
            return None;
        }
        result
    }

    fn start_virtual_output(
        &mut self,
        target: VirtualTargetType,
        _hide_device_id: Option<&str>,
    ) -> Result<()> {
        if matches!(target, VirtualTargetType::Xbox360 | VirtualTargetType::DualShock4) {
            warn!("macOS DriverKit virtual gamepad not installed; keyboard/mouse actions will still emit via CGEvent.");
        }
        Ok(())
    }

    fn emit_output(&mut self, frame: &VirtualOutputFrame) -> Result<()> {
        let Ok(src) = CGEventSource::new(CGEventSourceStateID::HIDSystemState) else {
            return Ok(());
        };

        for key in frame.held_keys.difference(&self.prev_keys) {
            if let Some(code) = keycode_to_mac_vk(key) {
                if let Ok(ev) = CGEvent::new_keyboard_event(src.clone(), code, true) {
                    ev.post(CGEventTapLocation::HID);
                }
            }
        }
        for key in self.prev_keys.difference(&frame.held_keys) {
            if let Some(code) = keycode_to_mac_vk(key) {
                if let Ok(ev) = CGEvent::new_keyboard_event(src.clone(), code, false) {
                    ev.post(CGEventTapLocation::HID);
                }
            }
        }

        if frame.mouse_delta_x.abs() > 0.1 || frame.mouse_delta_y.abs() > 0.1 {
            self.cursor_x += frame.mouse_delta_x as f64;
            self.cursor_y += frame.mouse_delta_y as f64;
            if let Ok(ev) = CGEvent::new_mouse_event(
                src.clone(),
                CGEventType::MouseMoved,
                CGPoint::new(self.cursor_x, self.cursor_y),
                CGMouseButton::Left,
            ) {
                ev.set_integer_value_field(
                    EventField::MOUSE_EVENT_DELTA_X,
                    frame.mouse_delta_x.round() as i64,
                );
                ev.set_integer_value_field(
                    EventField::MOUSE_EVENT_DELTA_Y,
                    frame.mouse_delta_y.round() as i64,
                );
                ev.post(CGEventTapLocation::HID);
            }
        }

        for mb in frame.held_mouse_buttons.difference(&self.prev_mouse_buttons) {
            let (ty, btn) = match mb {
                MouseButton::Right => (CGEventType::RightMouseDown, CGMouseButton::Right),
                MouseButton::Middle => (CGEventType::OtherMouseDown, CGMouseButton::Center),
                _ => (CGEventType::LeftMouseDown, CGMouseButton::Left),
            };
            if let Ok(ev) = CGEvent::new_mouse_event(
                src.clone(),
                ty,
                CGPoint::new(self.cursor_x, self.cursor_y),
                btn,
            ) {
                ev.post(CGEventTapLocation::HID);
            }
        }
        for mb in self.prev_mouse_buttons.difference(&frame.held_mouse_buttons) {
            let (ty, btn) = match mb {
                MouseButton::Right => (CGEventType::RightMouseUp, CGMouseButton::Right),
                MouseButton::Middle => (CGEventType::OtherMouseUp, CGMouseButton::Center),
                _ => (CGEventType::LeftMouseUp, CGMouseButton::Left),
            };
            if let Ok(ev) = CGEvent::new_mouse_event(
                src.clone(),
                ty,
                CGPoint::new(self.cursor_x, self.cursor_y),
                btn,
            ) {
                ev.post(CGEventTapLocation::HID);
            }
        }

        if frame.mouse_scroll_y != 0 {
            if let Ok(ev) = CGEvent::new(src) {
                ev.set_type(CGEventType::ScrollWheel);
                ev.set_integer_value_field(
                    EventField::SCROLL_WHEEL_EVENT_DELTA_AXIS_1,
                    frame.mouse_scroll_y as i64,
                );
                ev.post(CGEventTapLocation::HID);
            }
        }

        self.prev_keys = frame.held_keys.clone();
        self.prev_mouse_buttons = frame.held_mouse_buttons.clone();
        Ok(())
    }

    fn stop_virtual_output(&mut self) {
        self.prev_keys.clear();
        self.prev_mouse_buttons.clear();
    }
}

fn keycode_to_mac_vk(key: &KeyCode) -> Option<u16> {
    use KeyCode::*;
    Some(match key {
        A => 0x00, S => 0x01, D => 0x02, F => 0x03, H => 0x04, G => 0x05,
        Z => 0x06, X => 0x07, C => 0x08, V => 0x09, B => 0x0B, Q => 0x0C,
        W => 0x0D, E => 0x0E, R => 0x0F, Y => 0x10, T => 0x11,
        Num1 => 0x12, Num2 => 0x13, Num3 => 0x14, Num4 => 0x15, Num6 => 0x16,
        Num5 => 0x17, Num9 => 0x19, Num7 => 0x1A, Num8 => 0x1C, Num0 => 0x1D,
        O => 0x1F, U => 0x20, I => 0x22, P => 0x23, Enter => 0x24, L => 0x25,
        J => 0x26, K => 0x28, N => 0x2D, M => 0x2E, Tab => 0x30, Space => 0x31,
        Backspace => 0x33, Escape => 0x35, Super => 0x37, LeftShift => 0x38,
        LeftAlt => 0x3A, LeftCtrl => 0x3B, RightShift => 0x3C, RightAlt => 0x3D,
        RightCtrl => 0x3E, F1 => 0x7A, F2 => 0x78, F3 => 0x63, F4 => 0x76,
        F5 => 0x60, F6 => 0x61, F7 => 0x62, F8 => 0x64, F9 => 0x65,
        F10 => 0x6D, F11 => 0x67, F12 => 0x6F,
        ArrowLeft => 0x7B, ArrowRight => 0x7C, ArrowDown => 0x7D, ArrowUp => 0x7E,
        _ => return None,
    })
}
