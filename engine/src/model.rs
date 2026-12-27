use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, BTreeSet};

/// Canonical hardware buttons across all supported controllers
/// (Google Stadia, Xbox, PlayStation DS4/DualSense, Switch Pro, Steam, Generic HID).
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LogicalButton {
    South,      // A (Xbox/Stadia), Cross (PS), B (Nintendo)
    East,       // B (Xbox/Stadia), Circle (PS), A (Nintendo)
    West,       // X (Xbox/Stadia), Square (PS), Y (Nintendo)
    North,      // Y (Xbox/Stadia), Triangle (PS), X (Nintendo)
    LeftBumper, // LB / L1
    RightBumper,// RB / R1
    LeftTriggerBtn,
    RightTriggerBtn,
    Back,       // View / Options(...) / Share / Minus
    Start,      // Menu / Options(≡) / Plus
    Guide,      // Xbox / Stadia / PS / Home
    LeftStick,  // L3 / LS Click
    RightStick, // R3 / RS Click
    DpadUp,
    DpadDown,
    DpadLeft,
    DpadRight,
    Capture,    // Stadia Capture / Switch Capture / DualSense Create
    Assistant,  // Stadia Assistant / DualSense Mute
    Touchpad,   // DualShock 4 / DualSense Touchpad click
}

impl LogicalButton {
    pub fn all() -> &'static [LogicalButton] {
        use LogicalButton::*;
        &[
            South, East, West, North,
            LeftBumper, RightBumper, LeftTriggerBtn, RightTriggerBtn,
            Back, Start, Guide, LeftStick, RightStick,
            DpadUp, DpadDown, DpadLeft, DpadRight,
            Capture, Assistant, Touchpad,
        ]
    }
}

/// Virtual output personality presented to games and the OS.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum VirtualTargetType {
    /// Virtual Xbox 360 (XInput) — recognized out of the box by Steam & Xbox PC.
    Xbox360,
    /// Virtual Sony DualShock 4 layout.
    DualShock4,
    /// Keyboard & Mouse emulation.
    KeyboardMouse,
}

/// Known controller hardware families for friendly display names and HID decoding.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ControllerKind {
    GoogleStadia,
    Xbox,
    DualSense,
    DualShock4,
    SwitchPro,
    SteamController,
    GenericHid,
    Simulated,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ConnectionType {
    Usb,
    Bluetooth,
    Virtual,
    Unknown,
}

/// Metadata for a detected physical (or simulated) controller.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DeviceInfo {
    pub id: String,
    pub name: String,
    pub vendor_id: u16,
    pub product_id: u16,
    pub kind: ControllerKind,
    pub connection: ConnectionType,
    pub connected: bool,
    pub is_simulated: bool,
    pub battery_percent: Option<u8>,
}

/// Complete normalized snapshot of a controller's current inputs.
/// Sticks: -1.0..=1.0 (right/up positive). Triggers: 0.0..=1.0.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct ControllerInputState {
    pub buttons: BTreeSet<LogicalButton>,
    pub left_stick_x: f32,
    pub left_stick_y: f32,
    pub right_stick_x: f32,
    pub right_stick_y: f32,
    pub left_trigger: f32,
    pub right_trigger: f32,
}

impl ControllerInputState {
    pub fn is_pressed(&self, btn: LogicalButton) -> bool {
        self.buttons.contains(&btn)
    }

    pub fn set_button(&mut self, btn: LogicalButton, pressed: bool) {
        if pressed {
            self.buttons.insert(btn);
        } else {
            self.buttons.remove(&btn);
        }
    }
}

/// Cross-platform key identifiers for Keyboard & Mouse profile output.
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum KeyCode {
    A, B, C, D, E, F, G, H, I, J, K, L, M,
    N, O, P, Q, R, S, T, U, V, W, X, Y, Z,
    Num0, Num1, Num2, Num3, Num4, Num5, Num6, Num7, Num8, Num9,
    F1, F2, F3, F4, F5, F6, F7, F8, F9, F10, F11, F12,
    Space, Enter, Escape, Tab, Backspace, Delete,
    LeftShift, RightShift, LeftCtrl, RightCtrl, LeftAlt, RightAlt, Super,
    ArrowUp, ArrowDown, ArrowLeft, ArrowRight,
    PrintScreen, Home, End, PageUp, PageDown,
    VolumeUp, VolumeDown, VolumeMute, MediaPlayPause, MediaNext, MediaPrev,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MouseButton {
    Left,
    Right,
    Middle,
    Back,
    Forward,
}

/// Output action triggered when a physical button is held.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum OutputAction {
    GamepadButton { button: LogicalButton },
    Key { key: KeyCode },
    MouseButton { button: MouseButton },
    Disabled,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum StickOutputMode {
    LeftStick,
    RightStick,
    Mouse,
    WasdKeys,
    Disabled,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct StickConfig {
    pub output_mode: StickOutputMode,
    pub inner_deadzone: f32,
    pub outer_deadzone: f32,
    pub mouse_speed: f32,
    pub digital_threshold: f32,
}

impl StickConfig {
    pub fn default_left() -> Self {
        Self {
            output_mode: StickOutputMode::LeftStick,
            inner_deadzone: 0.08,
            outer_deadzone: 0.98,
            mouse_speed: 14.0,
            digital_threshold: 0.35,
        }
    }

    pub fn default_right() -> Self {
        Self {
            output_mode: StickOutputMode::RightStick,
            inner_deadzone: 0.08,
            outer_deadzone: 0.98,
            mouse_speed: 18.0,
            digital_threshold: 0.35,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TriggerOutputMode {
    LeftTrigger,
    RightTrigger,
    MouseLeft,
    MouseRight,
    Disabled,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TriggerConfig {
    pub output_mode: TriggerOutputMode,
    pub deadzone: f32,
}

impl TriggerConfig {
    pub fn default_left() -> Self {
        Self {
            output_mode: TriggerOutputMode::LeftTrigger,
            deadzone: 0.04,
        }
    }

    pub fn default_right() -> Self {
        Self {
            output_mode: TriggerOutputMode::RightTrigger,
            deadzone: 0.04,
        }
    }
}

/// Target controller conversion profile.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct RemapProfile {
    pub id: String,
    pub name: String,
    pub description: String,
    pub target: VirtualTargetType,
    pub hide_physical_device: bool,
    pub buttons: BTreeMap<LogicalButton, OutputAction>,
    pub left_stick: StickConfig,
    pub right_stick: StickConfig,
    pub left_trigger: TriggerConfig,
    pub right_trigger: TriggerConfig,
}

/// Computed virtual output frame emitted to the OS virtual controller / KB+Mouse driver.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct VirtualOutputFrame {
    pub gamepad_buttons: BTreeSet<LogicalButton>,
    pub left_stick_x: f32,
    pub left_stick_y: f32,
    pub right_stick_x: f32,
    pub right_stick_y: f32,
    pub left_trigger: f32,
    pub right_trigger: f32,
    pub held_keys: BTreeSet<KeyCode>,
    pub held_mouse_buttons: BTreeSet<MouseButton>,
    pub mouse_delta_x: f32,
    pub mouse_delta_y: f32,
    pub mouse_scroll_y: i32,
}

/// OS virtual controller driver status reported to the UI.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SystemHealth {
    pub os: String,
    pub virtual_gamepad_available: bool,
    pub virtual_gamepad_driver: String,
    pub device_hiding_available: bool,
    pub device_hiding_driver: String,
    pub keyboard_mouse_available: bool,
    pub warnings: Vec<String>,
    pub setup_steps: Vec<String>,
}
