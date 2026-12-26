use crate::model::{ConnectionType, ControllerInputState, ControllerKind, DeviceInfo, LogicalButton};

/// Known USB/Bluetooth Vendor & Product IDs for zero-config controller detection.
pub const VID_GOOGLE: u16 = 0x18D1;
pub const PID_STADIA: u16 = 0x9400;

pub const VID_MICROSOFT: u16 = 0x045E;
pub const VID_SONY: u16 = 0x054C;
pub const PID_DS4_V1: u16 = 0x05C4;
pub const PID_DS4_V2: u16 = 0x09CC;
pub const PID_DUALSENSE: u16 = 0x0CE6;
pub const PID_DUALSENSE_EDGE: u16 = 0x0DF2;

pub const VID_NINTENDO: u16 = 0x057E;
pub const PID_SWITCH_PRO: u16 = 0x2009;
pub const PID_JOYCON_L: u16 = 0x2006;
pub const PID_JOYCON_R: u16 = 0x2007;

pub const VID_VALVE: u16 = 0x28DE;
pub const PID_STEAM_WIRED: u16 = 0x1102;
pub const PID_STEAM_DONGLE: u16 = 0x1142;

pub const VID_8BITDO: u16 = 0x2DC8;

/// Identify controller family from USB/Bluetooth Vendor ID and Product ID.
pub fn identify_controller(vid: u16, pid: u16, product_name: Option<&str>) -> ControllerKind {
    match (vid, pid) {
        (VID_GOOGLE, PID_STADIA) => ControllerKind::GoogleStadia,
        (VID_SONY, PID_DUALSENSE | PID_DUALSENSE_EDGE) => ControllerKind::DualSense,
        (VID_SONY, PID_DS4_V1 | PID_DS4_V2) => ControllerKind::DualShock4,
        (VID_NINTENDO, PID_SWITCH_PRO | PID_JOYCON_L | PID_JOYCON_R) => ControllerKind::SwitchPro,
        (VID_VALVE, PID_STEAM_WIRED | PID_STEAM_DONGLE) => ControllerKind::SteamController,
        (VID_MICROSOFT, _) => ControllerKind::Xbox,
        _ => {
            if let Some(name) = product_name {
                let lower = name.to_ascii_lowercase();
                if lower.contains("stadia") {
                    return ControllerKind::GoogleStadia;
                }
                if lower.contains("dualsense") {
                    return ControllerKind::DualSense;
                }
                if lower.contains("dualshock") || lower.contains("wireless controller") {
                    return ControllerKind::DualShock4;
                }
                if lower.contains("pro controller") || lower.contains("nintendo") {
                    return ControllerKind::SwitchPro;
                }
                if lower.contains("steam") {
                    return ControllerKind::SteamController;
                }
                if lower.contains("xbox") || lower.contains("xinput") {
                    return ControllerKind::Xbox;
                }
            }
            ControllerKind::GenericHid
        }
    }
}

pub fn friendly_name(vid: u16, pid: u16, raw_name: Option<&str>) -> String {
    match (vid, pid) {
        (VID_GOOGLE, PID_STADIA) => "Google Stadia Controller".to_string(),
        (VID_SONY, PID_DUALSENSE) => "Sony DualSense Controller".to_string(),
        (VID_SONY, PID_DUALSENSE_EDGE) => "Sony DualSense Edge".to_string(),
        (VID_SONY, PID_DS4_V1 | PID_DS4_V2) => "Sony DualShock 4".to_string(),
        (VID_NINTENDO, PID_SWITCH_PRO) => "Nintendo Switch Pro Controller".to_string(),
        (VID_VALVE, PID_STEAM_WIRED | PID_STEAM_DONGLE) => "Valve Steam Controller".to_string(),
        _ => raw_name
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(ToString::to_string)
            .unwrap_or_else(|| format!("HID Gamepad ({vid:04X}:{pid:04X})")),
    }
}

/// Convert an 8-bit unsigned HID axis (`0..=255`, center ~`128`) into normalized `[-1.0, 1.0]`.
#[inline]
fn u8_axis_to_f32(raw: u8, invert: bool) -> f32 {
    // Stadia & standard HID sticks rest at 0x80 (128).
    let centered = (raw as f32 - 128.0) / 127.5;
    let clamped = centered.clamp(-1.0, 1.0);
    if invert {
        -clamped
    } else {
        clamped
    }
}

/// Decode a standard 8-way HID hat switch (0=N, 1=NE, 2=E, 3=SE, 4=S, 5=SW, 6=W, 7=NW, >=8=Neutral).
fn apply_hat_dpad(state: &mut ControllerInputState, hat: u8) {
    let hat_val = hat & 0x0F;
    let up = matches!(hat_val, 0 | 1 | 7);
    let right = matches!(hat_val, 1 | 2 | 3);
    let down = matches!(hat_val, 3 | 4 | 5);
    let left = matches!(hat_val, 5 | 6 | 7);
    state.set_button(LogicalButton::DpadUp, up);
    state.set_button(LogicalButton::DpadRight, right);
    state.set_button(LogicalButton::DpadDown, down);
    state.set_button(LogicalButton::DpadLeft, left);
}

/// Parse raw HID input report from a **Google Stadia Controller** (USB & Bluetooth LE).
///
/// Protocol layout (VID `0x18D1`, PID `0x9400`, Report ID `0x03`, 10+ bytes):
/// - `data[0]`: Report ID (`0x03`)
/// - `data[1]`: D-Pad Hat Switch (0..7, 8 = neutral)
/// - `data[2]`: R3 (bit 7), Back/`...` (bit 6), Start/`≡` (bit 5), Guide/Stadia (bit 4),
///              RT digital (bit 3), LT digital (bit 2), Assistant (bit 1), Capture (bit 0)
/// - `data[3]`: A (bit 6), B (bit 5), X (bit 4), Y (bit 3), LB (bit 2), RB (bit 1), L3 (bit 0)
/// - `data[4]`: Left Stick X (`1..=255`, center `128`)
/// - `data[5]`: Left Stick Y (`1..=255`, center `128`, inverted: 0 = up)
/// - `data[6]`: Right Stick X (`1..=255`, center `128`)
/// - `data[7]`: Right Stick Y (`1..=255`, center `128`, inverted: 0 = up)
/// - `data[8]`: Left Trigger (`0..=255`)
/// - `data[9]`: Right Trigger (`0..=255`)
pub fn parse_stadia_hid_report(data: &[u8]) -> Option<ControllerInputState> {
    // Support both numbered report (starts with 0x03, len >= 10) and stripped report (len == 9)
    let offset = if data.len() >= 10 && data[0] == 0x03 {
        1
    } else if data.len() == 9 {
        0
    } else {
        return None;
    };

    let hat = data[offset];
    let b = data[offset + 1];
    let c = data[offset + 2];

    let mut state = ControllerInputState::default();
    apply_hat_dpad(&mut state, hat);

    // Primary face & shoulder buttons
    state.set_button(LogicalButton::South, (c & 0b0100_0000) != 0); // A
    state.set_button(LogicalButton::East, (c & 0b0010_0000) != 0);  // B
    state.set_button(LogicalButton::West, (c & 0b0001_0000) != 0);  // X
    state.set_button(LogicalButton::North, (c & 0b0000_1000) != 0); // Y
    state.set_button(LogicalButton::LeftBumper, (c & 0b0000_0100) != 0);
    state.set_button(LogicalButton::RightBumper, (c & 0b0000_0010) != 0);
    state.set_button(LogicalButton::LeftStick, (c & 0b0000_0001) != 0);

    // Center & Stadia-specific extra buttons
    state.set_button(LogicalButton::RightStick, (b & 0b1000_0000) != 0);
    state.set_button(LogicalButton::Back, (b & 0b0100_0000) != 0);      // Options (...)
    state.set_button(LogicalButton::Start, (b & 0b0010_0000) != 0);     // Menu (≡)
    state.set_button(LogicalButton::Guide, (b & 0b0001_0000) != 0);     // Stadia logo
    state.set_button(LogicalButton::RightTriggerBtn, (b & 0b0000_1000) != 0);
    state.set_button(LogicalButton::LeftTriggerBtn, (b & 0b0000_0100) != 0);
    state.set_button(LogicalButton::Assistant, (b & 0b0000_0010) != 0); // Google Assistant
    state.set_button(LogicalButton::Capture, (b & 0b0000_0001) != 0);   // Capture

    // Sticks (Stadia hardware encodes 1..=255 where 128 is center; normalize cleanly)
    let norm_stadia_stick = |v: u8| -> u8 {
        if v <= 0x7F && v > 0x00 {
            v - 1
        } else {
            v
        }
    };
    state.left_stick_x = u8_axis_to_f32(norm_stadia_stick(data[offset + 3]), false);
    state.left_stick_y = u8_axis_to_f32(norm_stadia_stick(data[offset + 4]), true);
    state.right_stick_x = u8_axis_to_f32(norm_stadia_stick(data[offset + 5]), false);
    state.right_stick_y = u8_axis_to_f32(norm_stadia_stick(data[offset + 6]), true);

    // Analog triggers
    state.left_trigger = data[offset + 7] as f32 / 255.0;
    state.right_trigger = data[offset + 8] as f32 / 255.0;

    // Also synthesize digital trigger bits if analog trigger pulled past 20%
    if state.left_trigger > 0.2 {
        state.set_button(LogicalButton::LeftTriggerBtn, true);
    }
    if state.right_trigger > 0.2 {
        state.set_button(LogicalButton::RightTriggerBtn, true);
    }

    Some(state)
}

/// Build the 5-byte HID output rumble report for Google Stadia Controller.
pub fn build_stadia_rumble_report(large_motor: u8, small_motor: u8) -> [u8; 5] {
    [0x05, large_motor, large_motor, small_motor, small_motor]
}

/// Parse Sony DualShock 4 USB report (Report ID `0x01`, 64 bytes) or Bluetooth basic report.
pub fn parse_ds4_hid_report(data: &[u8]) -> Option<ControllerInputState> {
    // USB Report 0x01: sticks at 1..4, hat+face at 5, shoulders/sys at 6, ps/tpad at 7, triggers at 8..9
    // BT Report 0x11: payload shifted by +2 bytes
    let base = match data.first().copied() {
        Some(0x01) if data.len() >= 10 => 1,
        Some(0x11) if data.len() >= 12 => 3,
        _ => return None,
    };

    let mut state = ControllerInputState::default();
    state.left_stick_x = u8_axis_to_f32(data[base], false);
    state.left_stick_y = u8_axis_to_f32(data[base + 1], true);
    state.right_stick_x = u8_axis_to_f32(data[base + 2], false);
    state.right_stick_y = u8_axis_to_f32(data[base + 3], true);

    let b5 = data[base + 4];
    let b6 = data[base + 5];
    let b7 = data[base + 6];

    apply_hat_dpad(&mut state, b5 & 0x0F);
    state.set_button(LogicalButton::West, (b5 & 0x10) != 0);  // Square
    state.set_button(LogicalButton::South, (b5 & 0x20) != 0); // Cross
    state.set_button(LogicalButton::East, (b5 & 0x40) != 0);  // Circle
    state.set_button(LogicalButton::North, (b5 & 0x80) != 0); // Triangle

    state.set_button(LogicalButton::LeftBumper, (b6 & 0x01) != 0);
    state.set_button(LogicalButton::RightBumper, (b6 & 0x02) != 0);
    state.set_button(LogicalButton::LeftTriggerBtn, (b6 & 0x04) != 0);
    state.set_button(LogicalButton::RightTriggerBtn, (b6 & 0x08) != 0);
    state.set_button(LogicalButton::Back, (b6 & 0x10) != 0);  // Share
    state.set_button(LogicalButton::Start, (b6 & 0x20) != 0); // Options
    state.set_button(LogicalButton::LeftStick, (b6 & 0x40) != 0);
    state.set_button(LogicalButton::RightStick, (b6 & 0x80) != 0);

    state.set_button(LogicalButton::Guide, (b7 & 0x01) != 0);    // PS
    state.set_button(LogicalButton::Touchpad, (b7 & 0x02) != 0); // Touchpad click

    state.left_trigger = data[base + 7] as f32 / 255.0;
    state.right_trigger = data[base + 8] as f32 / 255.0;
    Some(state)
}

/// Parse Sony DualSense USB report (Report ID `0x01`, 64 bytes) or Bluetooth extended report (`0x31`).
pub fn parse_dualsense_hid_report(data: &[u8]) -> Option<ControllerInputState> {
    let base = match data.first().copied() {
        Some(0x01) if data.len() >= 11 => 1,
        Some(0x31) if data.len() >= 12 => 2,
        _ => return None,
    };

    let mut state = ControllerInputState::default();
    state.left_stick_x = u8_axis_to_f32(data[base], false);
    state.left_stick_y = u8_axis_to_f32(data[base + 1], true);
    state.right_stick_x = u8_axis_to_f32(data[base + 2], false);
    state.right_stick_y = u8_axis_to_f32(data[base + 3], true);

    // DualSense USB puts triggers at base+4, base+5, then buttons at base+7, base+8, base+9
    state.left_trigger = data[base + 4] as f32 / 255.0;
    state.right_trigger = data[base + 5] as f32 / 255.0;

    let b8 = data[base + 7];
    let b9 = data[base + 8];
    let b10 = data[base + 9];

    apply_hat_dpad(&mut state, b8 & 0x0F);
    state.set_button(LogicalButton::West, (b8 & 0x10) != 0);
    state.set_button(LogicalButton::South, (b8 & 0x20) != 0);
    state.set_button(LogicalButton::East, (b8 & 0x40) != 0);
    state.set_button(LogicalButton::North, (b8 & 0x80) != 0);

    state.set_button(LogicalButton::LeftBumper, (b9 & 0x01) != 0);
    state.set_button(LogicalButton::RightBumper, (b9 & 0x02) != 0);
    state.set_button(LogicalButton::LeftTriggerBtn, (b9 & 0x04) != 0);
    state.set_button(LogicalButton::RightTriggerBtn, (b9 & 0x08) != 0);
    state.set_button(LogicalButton::Capture, (b9 & 0x10) != 0); // Create
    state.set_button(LogicalButton::Back, (b9 & 0x10) != 0);
    state.set_button(LogicalButton::Start, (b9 & 0x20) != 0);
    state.set_button(LogicalButton::LeftStick, (b9 & 0x40) != 0);
    state.set_button(LogicalButton::RightStick, (b9 & 0x80) != 0);

    state.set_button(LogicalButton::Guide, (b10 & 0x01) != 0);
    state.set_button(LogicalButton::Touchpad, (b10 & 0x02) != 0);
    state.set_button(LogicalButton::Assistant, (b10 & 0x04) != 0); // Mic mute button

    Some(state)
}

/// Create a built-in simulated Google Stadia Controller descriptor for instant UI testing.
pub fn simulated_stadia_device() -> DeviceInfo {
    DeviceInfo {
        id: "sim-stadia-01".to_string(),
        name: "Google Stadia Controller (Virtual Test Pad)".to_string(),
        vendor_id: VID_GOOGLE,
        product_id: PID_STADIA,
        kind: ControllerKind::GoogleStadia,
        connection: ConnectionType::Virtual,
        connected: true,
        is_simulated: true,
        battery_percent: Some(92),
    }
}
