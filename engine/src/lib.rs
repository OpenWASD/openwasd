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
    use crate::curves::{process_stick, process_trigger};
    use crate::model::{
        ControllerInputState, ControllerKind, KeyCode, LogicalButton, MouseButton, StickConfig,
        TriggerConfig,
    };
    use crate::presets::{preset_kb_mouse, preset_xbox360_standard};
    use crate::remapper::remap_frame;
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
        let report: [u8; 10] = [
            0x03,
            1,           // Up + Right
            0b0001_0011, // Guide + Assistant + Capture
            0b0100_0100, // A + LB
            255,         // Left Stick X = full right
            0,           // Left Stick Y = full up (inverted)
            128,         // Right Stick X = center
            128,         // Right Stick Y = center
            128,         // Left Trigger ~50%
            255,         // Right Trigger 100%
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

        assert_eq!(build_stadia_rumble_report(200, 100), [0x05, 200, 200, 100, 100]);
    }

    #[test]
    fn decodes_ds4_and_dualsense_reports() {
        let ds4 = [0x01, 128, 128, 255, 128, 0x20 | 0x04, 0x01, 0x01, 0, 255];
        let st = parse_ds4_hid_report(&ds4).expect("valid DS4 report");
        assert!(st.is_pressed(LogicalButton::South));
        assert!(st.is_pressed(LogicalButton::DpadDown));
        assert!(st.is_pressed(LogicalButton::LeftBumper));
        assert!(st.is_pressed(LogicalButton::Guide));
        assert!(st.right_stick_x > 0.95);
        assert!(st.right_trigger > 0.99);

        let ds = [0x01, 128, 128, 128, 128, 255, 0, 0, 0x80 | 0x08, 0x20, 0x05];
        let st_ds = parse_dualsense_hid_report(&ds).expect("valid DualSense report");
        assert!(st_ds.is_pressed(LogicalButton::North));
        assert!(st_ds.is_pressed(LogicalButton::Start));
        assert!(st_ds.is_pressed(LogicalButton::Guide));
        assert!(st_ds.is_pressed(LogicalButton::Assistant));
        assert!(st_ds.left_trigger > 0.99);
    }

    #[test]
    fn stick_and_trigger_deadzones_work() {
        let mut cfg = StickConfig::default_left();
        cfg.inner_deadzone = 0.15;
        cfg.outer_deadzone = 0.95;

        assert_eq!(process_stick(0.08, -0.05, &cfg), (0.0, 0.0));
        let (x, y) = process_stick(0.99, 0.0, &cfg);
        assert!((x - 1.0).abs() < 1e-4 && y.abs() < 1e-4);

        let trig = TriggerConfig::default_right();
        assert_eq!(process_trigger(0.02, &trig), 0.0);
        assert!(process_trigger(1.0, &trig) > 0.99);
    }

    #[test]
    fn converts_stadia_input_to_xbox360_and_kb_mouse() {
        let xbox = preset_xbox360_standard();
        let mut input = ControllerInputState::default();
        input.set_button(LogicalButton::South, true);
        input.set_button(LogicalButton::Guide, true);
        input.left_stick_x = 0.75;
        input.right_trigger = 0.9;

        let out_xbox = remap_frame(&xbox, &input);
        assert!(out_xbox.gamepad_buttons.contains(&LogicalButton::South));
        assert!(out_xbox.gamepad_buttons.contains(&LogicalButton::Guide));
        assert!(out_xbox.left_stick_x > 0.6);
        assert!(out_xbox.right_trigger > 0.8);

        let kbm = preset_kb_mouse();
        let out_kbm = remap_frame(&kbm, &input);
        assert!(out_kbm.held_keys.contains(&KeyCode::Space));
        assert!(out_kbm.held_keys.contains(&KeyCode::D));
        assert!(out_kbm.held_mouse_buttons.contains(&MouseButton::Left));
    }

    #[test]
    fn profile_store_seeds_active_presets() {
        let dir = std::env::temp_dir().join(format!("openwasd_test_{}", uuid::Uuid::new_v4()));
        let store = ProfileStore::open_dir(dir.clone()).expect("open temp store");
        let list = store.list().expect("list seeded presets");
        assert_eq!(list.len(), 4);
        assert_eq!(list[0].id, "preset-xbox360");
        assert!(list.iter().any(|p| p.id == "preset-switch"));
        let _ = std::fs::remove_dir_all(dir);
    }
}
