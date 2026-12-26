use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, BTreeSet};

/// Canonical hardware buttons across all supported controllers
/// (Xbox, Google Stadia, PlayStation DS4/DualSense, Switch Pro, Steam, Generic HID).
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LogicalButton {
    South,      // A (Xbox/Stadia), Cross (PS), B (Nintendo)
    East,       // B (Xbox/Stadia), Circle (PS), A (Nintendo)
    West,       // X (Xbox/Stadia), Square (PS), Y (Nintendo)
    North,      // Y (Xbox/Stadia), Triangle (PS), X (Nintendo)
    LeftBumper, // LB / L1
    RightBumper,// RB / R1
    LeftTriggerBtn,  // Digital LT / L2
    RightTriggerBtn, // Digital RT / R2
    Back,       // View / Options(...) / Share / Minus
    Start,      // Menu / Options(≡) / Plus
    Guide,      // Xbox / Stadia / PS / Home
    LeftStick,  // L3 / LS Click
    RightStick, // R3 / RS Click
    DpadUp,
    DpadDown,
    DpadLeft,
    DpadRight,
    // Controller-specific extra buttons (first-class citizens!)
    Capture,    // Stadia Capture / Switch Capture / DualSense Create
    Assistant,  // Stadia Google Assistant / DualSense Mute
    Touchpad,   // DualShock 4 / DualSense Touchpad click
    Paddle1,    // Rear grip / Elite / Steam Controller Left Grip
    Paddle2,    // Rear grip / Elite / Steam Controller Right Grip
    Paddle3,
    Paddle4,
}

impl LogicalButton {
    pub fn all() -> &'static [LogicalButton] {
        use LogicalButton::*;
        &[
            South,
            East,
            West,
            North,
            LeftBumper,
            RightBumper,
            LeftTriggerBtn,
            RightTriggerBtn,
            Back,
            Start,
            Guide,
            LeftStick,
            RightStick,
            DpadUp,
            DpadDown,
            DpadLeft,
            DpadRight,
            Capture,
            Assistant,
            Touchpad,
            Paddle1,
            Paddle2,
            Paddle3,
            Paddle4,
        ]
    }
}

/// Canonical analog axes in normalized coordinates:
/// - Sticks: -1.0 (left/down) ..= 1.0 (right/up)
/// - Triggers: 0.0 (released) ..= 1.0 (fully pressed)
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LogicalAxis {
    LeftStickX,
    LeftStickY,
    RightStickX,
    RightStickY,
    LeftTrigger,
    RightTrigger,
}

/// Virtual output device personality presented to games and the OS.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum VirtualTargetType {
    /// Virtual Xbox 360 (XInput) — works with almost all Windows/Steam/Game Pass games.
    Xbox360,
    /// Virtual Sony DualShock 4 — works with PlayStation prompts / Remote Play.
    DualShock4,
    /// Pure Keyboard & Mouse emulation (like Steam Controller desktop configs).
    KeyboardMouse,
    /// Simultaneous Virtual Xbox 360 + Keyboard/Mouse shortcuts (e.g., Stadia Capture -> F12).
    HybridXboxKbMouse,
}

impl Default for VirtualTargetType {
    fn default() -> Self {
        Self::HybridXboxKbMouse
    }
}

/// Known hardware families for UI artwork and auto-mapping defaults.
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

/// Metadata for a detected physical (or simulated) input controller.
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

/// Complete normalized snapshot of a physical controller's current inputs.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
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

/// Cross-platform key identifiers for keyboard remapping & macros.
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

/// A single output action triggered by a button or macro step.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum OutputAction {
    /// Emit a virtual gamepad button (Xbox 360 / DualShock 4).
    GamepadButton { button: LogicalButton },
    /// Emit a virtual gamepad trigger press (e.g., mapping a button to full LT/RT).
    GamepadTrigger { axis: LogicalAxis, value: f32 },
    /// Hold a keyboard key.
    Key { key: KeyCode },
    /// Hold a chord of keyboard keys simultaneously (e.g., Win+Alt+PrintScreen, Alt+Tab).
    KeyChord { keys: Vec<KeyCode> },
    /// Hold a mouse button.
    MouseButton { button: MouseButton },
    /// Emit mouse wheel scroll ticks while active.
    MouseScroll { delta_y: i32 },
    /// Temporarily (hold) or persistently (toggle) switch to Shift Layer 0..3.
    ShiftLayer { layer: u8, toggle: bool },
    /// Execute a timed sequence of actions (macro / combo).
    Macro { steps: Vec<MacroStep> },
    /// Explicitly unmap / mute this button so it produces no output.
    Disabled,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MacroStep {
    pub action: Box<OutputAction>,
    /// Duration to hold this step in milliseconds.
    pub hold_ms: u32,
    /// Delay after releasing before moving to the next step in milliseconds.
    pub delay_after_ms: u32,
}

/// Activator behavior for a button binding (normal, turbo/rapid-fire, or latch toggle).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "mode", rename_all = "snake_case")]
pub enum ActivatorMode {
    Normal,
    /// Rapid-fire pulse while held.
    Turbo {
        /// Milliseconds per half-cycle (e.g. 50ms on / 50ms off = 10 Hz).
        interval_ms: u32,
    },
    /// Press once to latch ON, press again to release OFF.
    Toggle,
}

impl Default for ActivatorMode {
    fn default() -> Self {
        Self::Normal
    }
}

/// Binding definition for a single button on a given Shift Layer.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ButtonBinding {
    /// Primary and optional simultaneous secondary actions (multi-mapping).
    pub actions: Vec<OutputAction>,
    #[serde(default)]
    pub activator: ActivatorMode,
    #[serde(default)]
    pub label: Option<String>,
}

impl ButtonBinding {
    pub fn single(action: OutputAction) -> Self {
        Self {
            actions: vec![action],
            activator: ActivatorMode::Normal,
            label: None,
        }
    }

    pub fn gamepad(button: LogicalButton) -> Self {
        Self::single(OutputAction::GamepadButton { button })
    }
}

/// Response curve shape for analog sticks.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ResponseCurvePreset {
    Linear,
    Smooth,
    Aggressive,
    Delayed,
    Precision,
}

impl Default for ResponseCurvePreset {
    fn default() -> Self {
        Self::Linear
    }
}

/// What a physical analog stick outputs to.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum StickOutputMode {
    LeftStick,
    RightStick,
    Mouse,
    WasdKeys,
    ArrowKeys,
    Disabled,
}

/// Complete tuning configuration for a single analog stick.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct StickConfig {
    pub output_mode: StickOutputMode,
    /// Inner radial deadzone (0.0 ..= 0.5).
    pub inner_deadzone: f32,
    /// Outer saturation threshold (0.5 ..= 1.0).
    pub outer_deadzone: f32,
    pub curve: ResponseCurvePreset,
    /// Sensitivity multiplier (0.2 ..= 3.0).
    pub sensitivity: f32,
    pub invert_x: bool,
    pub invert_y: bool,
    /// Pixels per tick at max deflection when `output_mode == Mouse`.
    pub mouse_speed: f32,
    /// Activation threshold when `output_mode == WasdKeys | ArrowKeys`.
    pub digital_threshold: f32,
}

impl StickConfig {
    pub fn default_left() -> Self {
        Self {
            output_mode: StickOutputMode::LeftStick,
            inner_deadzone: 0.08,
            outer_deadzone: 0.98,
            curve: ResponseCurvePreset::Linear,
            sensitivity: 1.0,
            invert_x: false,
            invert_y: false,
            mouse_speed: 14.0,
            digital_threshold: 0.35,
        }
    }

    pub fn default_right() -> Self {
        Self {
            output_mode: StickOutputMode::RightStick,
            inner_deadzone: 0.08,
            outer_deadzone: 0.98,
            curve: ResponseCurvePreset::Linear,
            sensitivity: 1.0,
            invert_x: false,
            invert_y: false,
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
    KeySpace,
    Disabled,
}

/// Tuning configuration for an analog trigger (supports hair-trigger & digital actuation).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TriggerConfig {
    pub output_mode: TriggerOutputMode,
    /// Ignore noise below this threshold (0.0 ..= 0.5).
    pub deadzone: f32,
    /// Reach 100% output at this pull depth (0.1 ..= 1.0) for FPS hair-triggers.
    pub full_pull_threshold: f32,
    /// If true, snap immediately to 100% once past deadzone (digital hair trigger).
    pub hair_trigger: bool,
}

impl TriggerConfig {
    pub fn default_left() -> Self {
        Self {
            output_mode: TriggerOutputMode::LeftTrigger,
            deadzone: 0.04,
            full_pull_threshold: 0.95,
            hair_trigger: false,
        }
    }

    pub fn default_right() -> Self {
        Self {
            output_mode: TriggerOutputMode::RightTrigger,
            deadzone: 0.04,
            full_pull_threshold: 0.95,
            hair_trigger: false,
        }
    }
}

/// A single Shift Layer (Layer 0 = Main, Layers 1..=3 = Shift layers).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ShiftLayer {
    pub index: u8,
    pub name: String,
    pub color_hex: String,
    pub buttons: BTreeMap<LogicalButton, ButtonBinding>,
    pub left_stick: StickConfig,
    pub right_stick: StickConfig,
    pub left_trigger: TriggerConfig,
    pub right_trigger: TriggerConfig,
}

/// Complete remapping profile (saved as JSON and shareable across Windows/macOS/Linux).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct RemapProfile {
    pub id: String,
    pub name: String,
    pub description: String,
    pub target: VirtualTargetType,
    /// Optional preferred controller kind (e.g. GoogleStadia, SwitchPro) for UI display.
    pub source_hint: Option<ControllerKind>,
    /// Whether to attempt hiding the physical controller (HidHide on Windows, EVIOCGRAB on Linux).
    pub hide_physical_device: bool,
    /// Pass rumble/haptic feedback from the virtual controller back to the physical controller.
    pub pass_through_rumble: bool,
    pub layers: Vec<ShiftLayer>,
}

impl RemapProfile {
    pub fn layer(&self, idx: u8) -> &ShiftLayer {
        self.layers
            .iter()
            .find(|l| l.index == idx)
            .unwrap_or(&self.layers[0])
    }
}

/// Computed virtual output frame emitted at every tick (typically 125–250 Hz).
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct VirtualOutputFrame {
    pub active_layer: u8,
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

/// OS driver / permission health report shown in the Setup & Diagnostics screen.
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
