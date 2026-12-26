pub mod controllers;
pub mod curves;
pub mod ipc;
pub mod model;
pub mod platform;
pub mod presets;
pub mod remapper;
pub mod storage;

#[cfg(test)]
mod tests {
    use crate::controllers::{
        build_stadia_rumble_report, identify_controller, parse_ds4_hid_report,
        parse_dualsense_hid_report, parse_stadia_hid_report, PID_DUALSENSE, PID_STADIA, VID_GOOGLE,
        VID_SONY,
    };
    use crate::curves::{eval_curve, process_stick, process_trigger};
    use crate::model::{
        ActivatorMode, ButtonBinding, ControllerInputState, ControllerKind, KeyCode, LogicalButton,
        MacroStep, MouseButton, OutputAction, ResponseCurvePreset, StickConfig, TriggerConfig,
    };
    use crate::presets::{preset_fps_pro, preset_stadia_to_xbox360, preset_steam_desktop_kb_mouse};
    use crate::remapper::RemapEngine;
    use crate::storage::ProfileStore;

    #[test]
    fn identifies_google_stadia_and_dualsense_by_vid_pid() {
        assert_eq!(
            identify_controller(VID_GOOGLE, PID_STADIA, None),
            ControllerKind::GoogleStadia
        );
        assert_eq!(
            identify_controller(VID_SONY, PID_DUALSENSE, None),
            ControllerKind::DualSense
        );
        assert_eq!(
            identify_controller(0x0000, 0x0000, Some("Bluetooth Stadia Gamepad")),
            ControllerKind::GoogleStadia
        );
    }

    #[test]
    fn decodes_google_stadia_hid_report_accurately() {
        // Report ID 0x03, Hat = 1 (Up+Right), b = Guide(0x10) | Assistant(0x02) | Capture(0x01),
        // c = A(0x40) | LB(0x04), LS=(255, 0) [Right+Up], RS=(128, 128) [center], LT=128, RT=255
        let report: [u8; 10] = [
            0x03,
            1,                       // Up + Right
            0b0001_0011,             // Guide + Assistant + Capture
            0b0100_0100,             // A + LB
            255,                     // Left Stick X = full right
            0,                       // Left Stick Y = full up (inverted)
            128,                     // Right Stick X = center
            128,                     // Right Stick Y = center
            128,                     // Left Trigger ~50%
            255,                     // Right Trigger 100%
        ];
        let st = parse_stadia_hid_report(&report).expect("valid Stadia report");
        assert!(st.is_pressed(LogicalButton::DpadUp));
        assert!(st.is_pressed(LogicalButton::DpadRight));
        assert!(!st.is_pressed(LogicalButton::DpadDown));
        assert!(st.is_pressed(LogicalButton::South));
        assert!(st.is_pressed(LogicalButton::LeftBumper));
        assert!(st.is_pressed(LogicalButton::Guide));
        assert!(st.is_pressed(LogicalButton::Assistant));
        assert!(st.is_pressed(LogicalButton::Capture));
        assert!(st.left_stick_x > 0.95);
        assert!(st.left_stick_y > 0.95);
        assert!(st.right_stick_x.abs() < 0.02);
        assert!(st.right_stick_y.abs() < 0.02);
        assert!((st.left_trigger - 0.5).abs() < 0.02);
        assert!((st.right_trigger - 1.0).abs() < 0.01);

        let rumble = build_stadia_rumble_report(200, 100);
        assert_eq!(rumble, [0x05, 200, 200, 100, 100]);
    }

    #[test]
    fn decodes_ds4_and_dualsense_reports() {
        let ds4 = [0x01, 128, 128, 255, 128, 0x20 | 0x04, 0x01, 0x01, 0, 255];
        let st = parse_ds4_hid_report(&ds4).expect("valid DS4 report");
        assert!(st.is_pressed(LogicalButton::South)); // Cross
        assert!(st.is_pressed(LogicalButton::DpadDown));
        assert!(st.is_pressed(LogicalButton::LeftBumper));
        assert!(st.is_pressed(LogicalButton::Guide));
        assert!(st.right_stick_x > 0.95);
        assert!(st.right_trigger > 0.99);

        let ds = [0x01, 128, 128, 128, 128, 255, 0, 0, 0x80 | 0x08, 0x20, 0x05];
        let st_ds = parse_dualsense_hid_report(&ds).expect("valid DualSense report");
        assert!(st_ds.is_pressed(LogicalButton::North)); // Triangle
        assert!(st_ds.is_pressed(LogicalButton::Start));
        assert!(st_ds.is_pressed(LogicalButton::Guide));
        assert!(st_ds.is_pressed(LogicalButton::Assistant)); // Mute button
        assert!(st_ds.left_trigger > 0.99);
    }

    #[test]
    fn stick_deadzone_and_curves_work() {
        let mut cfg = StickConfig::default_left();
        cfg.inner_deadzone = 0.15;
        cfg.outer_deadzone = 0.95;

        // Inside deadzone -> zero
        assert_eq!(process_stick(0.08, -0.05, &cfg), (0.0, 0.0));
        // Beyond outer deadzone -> clamped to 1.0
        let (x, y) = process_stick(0.99, 0.0, &cfg);
        assert!((x - 1.0).abs() < 1e-4 && y.abs() < 1e-4);

        // Aggressive rises faster than delayed at t = 0.5
        assert!(
            eval_curve(0.5, ResponseCurvePreset::Aggressive)
                > eval_curve(0.5, ResponseCurvePreset::Delayed)
        );
    }

    #[test]
    fn hair_trigger_snaps_to_full() {
        let mut trig = TriggerConfig::default_right();
        trig.deadzone = 0.05;
        trig.hair_trigger = true;
        assert_eq!(process_trigger(0.03, &trig), 0.0);
        assert_eq!(process_trigger(0.08, &trig), 1.0);
    }

    #[test]
    fn stadia_preset_remaps_to_xbox360_and_shift_layer_desktop_mode() {
        let profile = preset_stadia_to_xbox360();
        let mut engine = RemapEngine::new();

        // Normal layer: A -> Xbox A, Capture -> F12
        let mut input = ControllerInputState::default();
        input.set_button(LogicalButton::South, true);
        input.set_button(LogicalButton::Capture, true);
        let f1 = engine.tick(&profile, &input, 8);
        assert_eq!(f1.active_layer, 0);
        assert!(f1.gamepad_buttons.contains(&LogicalButton::South));
        assert!(f1.held_keys.contains(&KeyCode::F12));

        // Hold Assistant -> enters Shift Layer 1 (Desktop & Media) where A = Left Click & Right Stick = Mouse!
        let mut shifted = ControllerInputState::default();
        shifted.set_button(LogicalButton::Assistant, true);
        shifted.set_button(LogicalButton::South, true);
        shifted.right_stick_x = 0.8;
        let f2 = engine.tick(&profile, &shifted, 8);
        assert_eq!(f2.active_layer, 1);
        assert!(f2.held_mouse_buttons.contains(&MouseButton::Left));
        assert!(f2.mouse_delta_x > 1.0);
    }

    #[test]
    fn turbo_and_toggle_and_macros_execute_accurately() {
        // Test Turbo on FPS preset RB (45ms half-period)
        let profile = preset_fps_pro();
        let mut engine = RemapEngine::new();
        let mut inp = ControllerInputState::default();
        inp.set_button(LogicalButton::RightBumper, true);

        let f_on = engine.tick(&profile, &inp, 20);
        assert!(f_on.gamepad_buttons.contains(&LogicalButton::RightBumper));
        let _ = engine.tick(&profile, &inp, 30); // total 50ms -> off window
        let f_off = engine.tick(&profile, &inp, 10);
        assert!(!f_off.gamepad_buttons.contains(&LogicalButton::RightBumper));

        // Test Macro on FPS preset Capture (Jump 60ms -> gap 35ms -> Crouch 80ms)
        engine.reset();
        let mut macro_in = ControllerInputState::default();
        macro_in.set_button(LogicalButton::Capture, true);
        let m1 = engine.tick(&profile, &macro_in, 40);
        assert!(m1.gamepad_buttons.contains(&LogicalButton::South));

        // Release trigger button; macro keeps running through delay into Crouch (East)
        let empty = ControllerInputState::default();
        let _ = engine.tick(&profile, &empty, 60); // crosses 60+35=95ms into step 1
        let m2 = engine.tick(&profile, &empty, 20);
        assert!(m2.gamepad_buttons.contains(&LogicalButton::East));

        // Test Toggle activator on Steam KB+Mouse LeftStick (Toggle Sprint = LeftShift)
        let steam = preset_steam_desktop_kb_mouse();
        engine.reset();
        let mut tap = ControllerInputState::default();
        tap.set_button(LogicalButton::LeftStick, true);
        let t1 = engine.tick(&steam, &tap, 8);
        assert!(t1.held_keys.contains(&KeyCode::LeftShift));
        let t2 = engine.tick(&steam, &empty, 8);
        assert!(t2.held_keys.contains(&KeyCode::LeftShift)); // still latched!
        let t3 = engine.tick(&steam, &tap, 8);
        assert!(!t3.held_keys.contains(&KeyCode::LeftShift)); // unlatched on second press!

        // Ensure custom toggle/macro bindings round-trip JSON cleanly
        let custom = ButtonBinding {
            actions: vec![OutputAction::Macro {
                steps: vec![MacroStep {
                    action: Box::new(OutputAction::Key { key: KeyCode::Space }),
                    hold_ms: 50,
                    delay_after_ms: 25,
                }],
            }],
            activator: ActivatorMode::Normal,
            label: Some("Tap Space".into()),
        };
        let encoded = serde_json::to_string(&custom).unwrap();
        let decoded: ButtonBinding = serde_json::from_str(&encoded).unwrap();
        assert_eq!(custom, decoded);
    }

    #[test]
    fn profile_store_seeds_and_persists_profiles() {
        let dir = std::env::temp_dir().join(format!("openwasd_test_{}", uuid::Uuid::new_v4()));
        let store = ProfileStore::open_dir(dir.clone()).expect("open temp store");
        let list = store.list().expect("list seeded presets");
        assert!(list.len() >= 4);
        assert!(list.iter().any(|p| p.id == "preset-stadia-xbox360"));

        let mut custom = preset_stadia_to_xbox360();
        custom.id = "my-custom-game".into();
        custom.name = "My Custom Game".into();
        store.save(&custom).expect("save custom");
        let list2 = store.list().expect("list updated");
        assert!(list2.iter().any(|p| p.id == "my-custom-game"));
        assert!(store.delete("my-custom-game").expect("delete custom"));
        let _ = std::fs::remove_dir_all(dir);
    }
}
