use crate::model::{
    KeyCode, LogicalButton, OutputAction, RemapProfile, StickConfig, StickOutputMode,
    TriggerConfig, TriggerOutputMode, VirtualTargetType,
};
use std::collections::BTreeMap;

fn standard_gamepad_buttons() -> BTreeMap<LogicalButton, OutputAction> {
    use LogicalButton::*;
    let mut m = BTreeMap::new();
    for btn in [
        South, East, West, North,
        LeftBumper, RightBumper,
        Back, Start, Guide,
        LeftStick, RightStick,
        DpadUp, DpadDown, DpadLeft, DpadRight,
    ] {
        m.insert(btn, OutputAction::GamepadButton { button: btn });
    }
    m.insert(Capture, OutputAction::Disabled);
    m.insert(Assistant, OutputAction::Disabled);
    m.insert(Touchpad, OutputAction::Disabled);
    m
}

/// Target Profile 1 (Default): Virtual Xbox 360 Controller.
/// Recognized out of the box by Steam, Xbox PC (Game Pass), and Windows games.
pub fn preset_xbox360_standard() -> RemapProfile {
    RemapProfile {
        id: "preset-xbox360".into(),
        name: "Xbox 360 Controller".into(),
        description: "Converts your connected controller 1:1 into a native Xbox 360 controller so Steam, Xbox PC (Game Pass), and Windows games recognize it out of the box.".into(),
        target: VirtualTargetType::Xbox360,
        hide_physical_device: true,
        buttons: standard_gamepad_buttons(),
        left_stick: StickConfig::default_left(),
        right_stick: StickConfig::default_right(),
        left_trigger: TriggerConfig::default_left(),
        right_trigger: TriggerConfig::default_right(),
    }
}

/// Target Profile 2: Virtual PlayStation DualShock 4.
pub fn preset_dualshock4() -> RemapProfile {
    let mut buttons = standard_gamepad_buttons();
    buttons.insert(
        LogicalButton::Touchpad,
        OutputAction::GamepadButton {
            button: LogicalButton::Touchpad,
        },
    );
    RemapProfile {
        id: "preset-universal-ds4".into(),
        name: "PlayStation DualShock 4".into(),
        description: "Emulates a Sony DualShock 4 layout for PlayStation button prompts and Remote Play.".into(),
        target: VirtualTargetType::DualShock4,
        hide_physical_device: true,
        buttons,
        left_stick: StickConfig::default_left(),
        right_stick: StickConfig::default_right(),
        left_trigger: TriggerConfig::default_left(),
        right_trigger: TriggerConfig::default_right(),
    }
}

/// Target Profile 3: Keyboard & Mouse (WASD + Mouse aim + L/R Click triggers).
pub fn preset_kb_mouse() -> RemapProfile {
    use LogicalButton::*;
    let mut buttons = BTreeMap::new();
    buttons.insert(South, OutputAction::Key { key: KeyCode::Space });
    buttons.insert(East, OutputAction::Key { key: KeyCode::LeftCtrl });
    buttons.insert(West, OutputAction::Key { key: KeyCode::R });
    buttons.insert(North, OutputAction::Key { key: KeyCode::E });
    buttons.insert(LeftStick, OutputAction::Key { key: KeyCode::LeftShift });
    buttons.insert(LeftBumper, OutputAction::Key { key: KeyCode::Q });
    buttons.insert(RightBumper, OutputAction::Key { key: KeyCode::F });
    buttons.insert(Start, OutputAction::Key { key: KeyCode::Escape });
    buttons.insert(Back, OutputAction::Key { key: KeyCode::Tab });
    buttons.insert(DpadUp, OutputAction::Key { key: KeyCode::ArrowUp });
    buttons.insert(DpadDown, OutputAction::Key { key: KeyCode::ArrowDown });
    buttons.insert(DpadLeft, OutputAction::Key { key: KeyCode::ArrowLeft });
    buttons.insert(DpadRight, OutputAction::Key { key: KeyCode::ArrowRight });

    let mut left_stick = StickConfig::default_left();
    left_stick.output_mode = StickOutputMode::WasdKeys;

    let mut right_stick = StickConfig::default_right();
    right_stick.output_mode = StickOutputMode::Mouse;

    let mut lt = TriggerConfig::default_left();
    lt.output_mode = TriggerOutputMode::MouseRight;

    let mut rt = TriggerConfig::default_right();
    rt.output_mode = TriggerOutputMode::MouseLeft;

    RemapProfile {
        id: "preset-steam-kb-mouse".into(),
        name: "Keyboard & Mouse".into(),
        description: "Maps left stick to WASD, right stick to Mouse, and triggers to Left/Right Click.".into(),
        target: VirtualTargetType::KeyboardMouse,
        hide_physical_device: true,
        buttons,
        left_stick,
        right_stick,
        left_trigger: lt,
        right_trigger: rt,
    }
}

/// Target Profile 3: Nintendo Switch Controller layout (A<->B and X<->Y swap).
pub fn preset_switch_controller() -> RemapProfile {
    use LogicalButton::*;
    let mut buttons = standard_gamepad_buttons();
    // Nintendo face layout swaps South/East (B/A) and West/North (Y/X)
    buttons.insert(South, OutputAction::GamepadButton { button: East });
    buttons.insert(East, OutputAction::GamepadButton { button: South });
    buttons.insert(West, OutputAction::GamepadButton { button: North });
    buttons.insert(North, OutputAction::GamepadButton { button: West });

    RemapProfile {
        id: "preset-switch".into(),
        name: "Switch Controller".into(),
        description: "Converts your controller to Nintendo Switch button layout (A↔B, X↔Y) over XInput/uinput.".into(),
        target: VirtualTargetType::Xbox360,
        hide_physical_device: true,
        buttons,
        left_stick: StickConfig::default_left(),
        right_stick: StickConfig::default_right(),
        left_trigger: TriggerConfig::default_left(),
        right_trigger: TriggerConfig::default_right(),
    }
}

pub fn default_presets() -> Vec<RemapProfile> {
    vec![
        preset_xbox360_standard(),
        preset_dualshock4(),
        preset_switch_controller(),
        preset_kb_mouse(),
    ]
}
