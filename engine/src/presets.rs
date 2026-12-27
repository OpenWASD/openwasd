use crate::model::{
    ActivatorMode, ButtonBinding, ControllerKind, KeyCode, LogicalButton, MacroStep, MouseButton,
    OutputAction, RemapProfile, ResponseCurvePreset, ShiftLayer, StickConfig, StickOutputMode,
    TriggerConfig, TriggerOutputMode, VirtualTargetType,
};
use std::collections::BTreeMap;

fn standard_xbox_buttons() -> BTreeMap<LogicalButton, ButtonBinding> {
    use LogicalButton::*;
    let mut m = BTreeMap::new();
    for btn in [
        South,
        East,
        West,
        North,
        LeftBumper,
        RightBumper,
        Back,
        Start,
        Guide,
        LeftStick,
        RightStick,
        DpadUp,
        DpadDown,
        DpadLeft,
        DpadRight,
    ] {
        m.insert(btn, ButtonBinding::gamepad(btn));
    }
    m
}

fn desktop_shift_layer(index: u8) -> ShiftLayer {
    let mut buttons = BTreeMap::new();
    buttons.insert(
        LogicalButton::South,
        ButtonBinding {
            actions: vec![OutputAction::MouseButton {
                button: MouseButton::Left,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Left Click".into()),
        },
    );
    buttons.insert(
        LogicalButton::East,
        ButtonBinding {
            actions: vec![OutputAction::MouseButton {
                button: MouseButton::Right,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Right Click".into()),
        },
    );
    buttons.insert(
        LogicalButton::West,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::Escape,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Escape".into()),
        },
    );
    buttons.insert(
        LogicalButton::North,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::Enter,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Enter".into()),
        },
    );
    buttons.insert(
        LogicalButton::DpadUp,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::VolumeUp,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Volume Up".into()),
        },
    );
    buttons.insert(
        LogicalButton::DpadDown,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::VolumeDown,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Volume Down".into()),
        },
    );
    buttons.insert(
        LogicalButton::DpadRight,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::MediaPlayPause,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Play/Pause".into()),
        },
    );
    buttons.insert(
        LogicalButton::RightBumper,
        ButtonBinding {
            actions: vec![OutputAction::KeyChord {
                keys: vec![KeyCode::LeftAlt, KeyCode::Tab],
            }],
            activator: ActivatorMode::Normal,
            label: Some("Alt + Tab".into()),
        },
    );
    buttons.insert(
        LogicalButton::LeftBumper,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::VolumeMute,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Mute Audio".into()),
        },
    );

    let mut right_stick = StickConfig::default_right();
    right_stick.output_mode = StickOutputMode::Mouse;
    right_stick.curve = ResponseCurvePreset::Precision;
    right_stick.mouse_speed = 18.0;

    let mut left_stick = StickConfig::default_left();
    left_stick.output_mode = StickOutputMode::ArrowKeys;

    let mut lt = TriggerConfig::default_left();
    lt.output_mode = TriggerOutputMode::MouseRight;
    let mut rt = TriggerConfig::default_right();
    rt.output_mode = TriggerOutputMode::MouseLeft;

    ShiftLayer {
        index,
        name: "Desktop & Media Shift".into(),
        color_hex: "#F59E0B".into(),
        buttons,
        left_stick,
        right_stick,
        left_trigger: lt,
        right_trigger: rt,
    }
}

fn empty_shift_layer(index: u8, name: &str, color_hex: &str) -> ShiftLayer {
    ShiftLayer {
        index,
        name: name.into(),
        color_hex: color_hex.into(),
        buttons: BTreeMap::new(),
        left_stick: StickConfig::default_left(),
        right_stick: StickConfig::default_right(),
        left_trigger: TriggerConfig::default_left(),
        right_trigger: TriggerConfig::default_right(),
    }
}

/// Built-in preset #1: Google Stadia Controller -> Virtual Xbox 360 + Smart Extra Buttons.
pub fn preset_stadia_to_xbox360() -> RemapProfile {
    let mut main_buttons = standard_xbox_buttons();

    // Put Google Stadia's two bonus buttons to real use!
    // Assistant -> Hold for Desktop Mouse & Media Shift Layer
    main_buttons.insert(
        LogicalButton::Assistant,
        ButtonBinding {
            actions: vec![OutputAction::ShiftLayer {
                layer: 1,
                toggle: false,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Hold: Desktop/Mouse Shift".into()),
        },
    );
    // Capture -> Screenshot shortcut (F12 for Steam / PrintScreen)
    main_buttons.insert(
        LogicalButton::Capture,
        ButtonBinding {
            actions: vec![OutputAction::Key { key: KeyCode::F12 }],
            activator: ActivatorMode::Normal,
            label: Some("Screenshot (F12)".into()),
        },
    );

    RemapProfile {
        id: "preset-stadia-xbox360".into(),
        name: "Google Stadia → Xbox 360 (Universal)".into(),
        description: "Turns a Bluetooth or USB Google Stadia Controller into a native Xbox 360 gamepad for every PC game (Steam, Game Pass, Epic). Hold Assistant for Mouse/Media Shift; press Capture for Screenshot (F12).".into(),
        target: VirtualTargetType::HybridXboxKbMouse,
        source_hint: Some(ControllerKind::GoogleStadia),
        hide_physical_device: true,
        pass_through_rumble: true,
        layers: vec![
            ShiftLayer {
                index: 0,
                name: "Main (Xbox 360)".into(),
                color_hex: "#06B6D4".into(),
                buttons: main_buttons,
                left_stick: StickConfig::default_left(),
                right_stick: StickConfig::default_right(),
                left_trigger: TriggerConfig::default_left(),
                right_trigger: TriggerConfig::default_right(),
            },
            desktop_shift_layer(1),
            empty_shift_layer(2, "Shift 2 (Custom)", "#A855F7"),
            empty_shift_layer(3, "Shift 3 (Custom)", "#10B981"),
        ],
    }
}

/// Built-in preset #2: Any Controller -> Virtual DualShock 4 (with Nintendo/Xbox layout normalization).
pub fn preset_any_to_ds4() -> RemapProfile {
    let mut main_buttons = standard_xbox_buttons();
    main_buttons.insert(
        LogicalButton::Capture,
        ButtonBinding::gamepad(LogicalButton::Back),
    );
    main_buttons.insert(
        LogicalButton::Assistant,
        ButtonBinding::gamepad(LogicalButton::Touchpad),
    );

    RemapProfile {
        id: "preset-universal-ds4".into(),
        name: "Universal → PlayStation DualShock 4".into(),
        description: "Emulates a Sony DualShock 4 controller for PlayStation Remote Play and games with PlayStation button prompts.".into(),
        target: VirtualTargetType::DualShock4,
        source_hint: Some(ControllerKind::DualShock4),
        hide_physical_device: true,
        pass_through_rumble: true,
        layers: vec![
            ShiftLayer {
                index: 0,
                name: "Main (DS4)".into(),
                color_hex: "#3B82F6".into(),
                buttons: main_buttons,
                left_stick: StickConfig::default_left(),
                right_stick: StickConfig::default_right(),
                left_trigger: TriggerConfig::default_left(),
                right_trigger: TriggerConfig::default_right(),
            },
            desktop_shift_layer(1),
            empty_shift_layer(2, "Shift 2", "#A855F7"),
            empty_shift_layer(3, "Shift 3", "#10B981"),
        ],
    }
}

/// Built-in preset #3: Steam Controller / Couch Gaming Keyboard & Mouse mode.
pub fn preset_steam_desktop_kb_mouse() -> RemapProfile {
    let mut buttons = BTreeMap::new();
    buttons.insert(
        LogicalButton::South,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::Space,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Jump (Space)".into()),
        },
    );
    buttons.insert(
        LogicalButton::East,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::LeftCtrl,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Crouch (Ctrl)".into()),
        },
    );
    buttons.insert(
        LogicalButton::West,
        ButtonBinding {
            actions: vec![OutputAction::Key { key: KeyCode::R }],
            activator: ActivatorMode::Normal,
            label: Some("Reload (R)".into()),
        },
    );
    buttons.insert(
        LogicalButton::North,
        ButtonBinding {
            actions: vec![OutputAction::Key { key: KeyCode::E }],
            activator: ActivatorMode::Normal,
            label: Some("Interact (E)".into()),
        },
    );
    buttons.insert(
        LogicalButton::LeftStick,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::LeftShift,
            }],
            activator: ActivatorMode::Toggle,
            label: Some("Toggle Sprint (Shift)".into()),
        },
    );
    buttons.insert(
        LogicalButton::LeftBumper,
        ButtonBinding {
            actions: vec![OutputAction::Key { key: KeyCode::Q }],
            activator: ActivatorMode::Normal,
            label: Some("Ability (Q)".into()),
        },
    );
    buttons.insert(
        LogicalButton::RightBumper,
        ButtonBinding {
            actions: vec![OutputAction::Key { key: KeyCode::F }],
            activator: ActivatorMode::Normal,
            label: Some("Melee (F)".into()),
        },
    );
    buttons.insert(
        LogicalButton::Start,
        ButtonBinding {
            actions: vec![OutputAction::Key {
                key: KeyCode::Escape,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Menu (Esc)".into()),
        },
    );
    buttons.insert(
        LogicalButton::Back,
        ButtonBinding {
            actions: vec![OutputAction::Key { key: KeyCode::Tab }],
            activator: ActivatorMode::Normal,
            label: Some("Scoreboard (Tab)".into()),
        },
    );
    buttons.insert(
        LogicalButton::DpadUp,
        ButtonBinding::single(OutputAction::Key { key: KeyCode::Num1 }),
    );
    buttons.insert(
        LogicalButton::DpadRight,
        ButtonBinding::single(OutputAction::Key { key: KeyCode::Num2 }),
    );
    buttons.insert(
        LogicalButton::DpadDown,
        ButtonBinding::single(OutputAction::Key { key: KeyCode::Num3 }),
    );
    buttons.insert(
        LogicalButton::DpadLeft,
        ButtonBinding::single(OutputAction::Key { key: KeyCode::Num4 }),
    );
    buttons.insert(
        LogicalButton::Assistant,
        ButtonBinding {
            actions: vec![OutputAction::ShiftLayer {
                layer: 1,
                toggle: true,
            }],
            activator: ActivatorMode::Normal,
            label: Some("Toggle Desktop Mode".into()),
        },
    );

    let mut left_stick = StickConfig::default_left();
    left_stick.output_mode = StickOutputMode::WasdKeys;

    let mut right_stick = StickConfig::default_right();
    right_stick.output_mode = StickOutputMode::Mouse;
    right_stick.curve = ResponseCurvePreset::Precision;
    right_stick.mouse_speed = 20.0;

    let mut lt = TriggerConfig::default_left();
    lt.output_mode = TriggerOutputMode::MouseRight;
    lt.hair_trigger = true;

    let mut rt = TriggerConfig::default_right();
    rt.output_mode = TriggerOutputMode::MouseLeft;
    rt.hair_trigger = true;

    RemapProfile {
        id: "preset-steam-kb-mouse".into(),
        name: "Steam-Style FPS & Desktop (KB + Mouse)".into(),
        description: "Maps any controller to WASD + Mouse aim + Hair-Trigger L/R Click for PC games without native controller support.".into(),
        target: VirtualTargetType::KeyboardMouse,
        source_hint: Some(ControllerKind::SteamController),
        hide_physical_device: true,
        pass_through_rumble: false,
        layers: vec![
            ShiftLayer {
                index: 0,
                name: "Main (WASD + Mouse)".into(),
                color_hex: "#10B981".into(),
                buttons,
                left_stick,
                right_stick,
                left_trigger: lt,
                right_trigger: rt,
            },
            desktop_shift_layer(1),
            empty_shift_layer(2, "Shift 2", "#A855F7"),
            empty_shift_layer(3, "Shift 3", "#F59E0B"),
        ],
    }
}

/// Built-in preset #4: Competitive FPS Xbox 360 (Hair-Triggers + Precision Aim + Turbo + Combo example).
pub fn preset_fps_pro() -> RemapProfile {
    let mut main_buttons = standard_xbox_buttons();
    // Example rapid-fire binding on Right Bumper
    main_buttons.insert(
        LogicalButton::RightBumper,
        ButtonBinding {
            actions: vec![OutputAction::GamepadButton {
                button: LogicalButton::RightBumper,
            }],
            activator: ActivatorMode::Turbo { interval_ms: 45 },
            label: Some("RB Rapid Fire (11 Hz)".into()),
        },
    );
    // Example quick crouch-jump combo on Capture button
    main_buttons.insert(
        LogicalButton::Capture,
        ButtonBinding {
            actions: vec![OutputAction::Macro {
                steps: vec![
                    MacroStep {
                        action: Box::new(OutputAction::GamepadButton {
                            button: LogicalButton::South,
                        }),
                        hold_ms: 60,
                        delay_after_ms: 35,
                    },
                    MacroStep {
                        action: Box::new(OutputAction::GamepadButton {
                            button: LogicalButton::East,
                        }),
                        hold_ms: 80,
                        delay_after_ms: 0,
                    },
                ],
            }],
            activator: ActivatorMode::Normal,
            label: Some("Jump + Crouch Combo".into()),
        },
    );

    let mut right_stick = StickConfig::default_right();
    right_stick.inner_deadzone = 0.04;
    right_stick.curve = ResponseCurvePreset::Precision;
    right_stick.sensitivity = 1.15;

    let mut lt = TriggerConfig::default_left();
    lt.hair_trigger = true;
    lt.deadzone = 0.05;

    let mut rt = TriggerConfig::default_right();
    rt.hair_trigger = true;
    rt.deadzone = 0.05;

    RemapProfile {
        id: "preset-fps-pro".into(),
        name: "Competitive FPS (Xbox 360 + Hair Triggers)".into(),
        description: "Low-deadzone precision right stick, instant digital hair-triggers, rapid-fire RB, and jump-crouch macro example.".into(),
        target: VirtualTargetType::Xbox360,
        source_hint: Some(ControllerKind::Xbox),
        hide_physical_device: true,
        pass_through_rumble: true,
        layers: vec![
            ShiftLayer {
                index: 0,
                name: "Main (FPS Pro)".into(),
                color_hex: "#EF4444".into(),
                buttons: main_buttons,
                left_stick: StickConfig::default_left(),
                right_stick,
                left_trigger: lt,
                right_trigger: rt,
            },
            desktop_shift_layer(1),
            empty_shift_layer(2, "Shift 2", "#A855F7"),
            empty_shift_layer(3, "Shift 3", "#10B981"),
        ],
    }
}

/// Focused default preset: pure 1:1 Virtual Xbox 360 controller conversion.
/// Works out of the box with Steam, Xbox PC / Game Pass, Epic Games, and Windows games
/// for Google Stadia (Bluetooth & USB) and any other HID/Bluetooth controller.
pub fn preset_xbox360_standard() -> RemapProfile {
    let mut main_buttons = standard_xbox_buttons();
    main_buttons.insert(
        LogicalButton::Capture,
        ButtonBinding::single(OutputAction::Disabled),
    );
    main_buttons.insert(
        LogicalButton::Assistant,
        ButtonBinding::single(OutputAction::Disabled),
    );

    RemapProfile {
        id: "preset-xbox360".into(),
        name: "Xbox 360 Controller".into(),
        description: "Converts your connected controller 1:1 into a native Xbox 360 controller so Steam, Xbox PC (Game Pass), and Windows games recognize it out of the box.".into(),
        target: VirtualTargetType::Xbox360,
        source_hint: Some(ControllerKind::GoogleStadia),
        hide_physical_device: true,
        pass_through_rumble: true,
        layers: vec![ShiftLayer {
            index: 0,
            name: "Xbox 360".into(),
            color_hex: "#10B981".into(),
            buttons: main_buttons,
            left_stick: StickConfig::default_left(),
            right_stick: StickConfig::default_right(),
            left_trigger: TriggerConfig::default_left(),
            right_trigger: TriggerConfig::default_right(),
        }],
    }
}

pub fn default_presets() -> Vec<RemapProfile> {
    vec![
        preset_xbox360_standard(),
        preset_any_to_ds4(),
        preset_steam_desktop_kb_mouse(),
    ]
}
