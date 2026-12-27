use crate::curves::{process_stick, process_trigger};
use crate::model::{
    ControllerInputState, KeyCode, LogicalButton, MouseButton, OutputAction, RemapProfile,
    StickConfig, StickOutputMode, TriggerConfig, TriggerOutputMode, VirtualOutputFrame,
};

/// Translate a single physical controller input snapshot into a virtual output frame
/// according to the selected target profile (Xbox 360, DualShock 4, or Keyboard & Mouse).
pub fn remap_frame(profile: &RemapProfile, input: &ControllerInputState) -> VirtualOutputFrame {
    let mut frame = VirtualOutputFrame::default();

    // 1. Map pressed buttons
    for &btn in LogicalButton::all() {
        if !input.is_pressed(btn) {
            continue;
        }
        match profile.buttons.get(&btn) {
            Some(OutputAction::GamepadButton { button }) => {
                frame.gamepad_buttons.insert(*button);
            }
            Some(OutputAction::Key { key }) => {
                frame.held_keys.insert(key.clone());
            }
            Some(OutputAction::MouseButton { button }) => {
                frame.held_mouse_buttons.insert(*button);
            }
            Some(OutputAction::Disabled) => {}
            // Default 1:1 passthrough for unmapped buttons
            None => {
                frame.gamepad_buttons.insert(btn);
            }
        }
    }

    // 2. Map analog sticks
    apply_stick(&mut frame, input.left_stick_x, input.left_stick_y, &profile.left_stick);
    apply_stick(&mut frame, input.right_stick_x, input.right_stick_y, &profile.right_stick);

    // 3. Map analog triggers
    apply_trigger(&mut frame, input.left_trigger, &profile.left_trigger);
    apply_trigger(&mut frame, input.right_trigger, &profile.right_trigger);

    frame
}

fn apply_stick(frame: &mut VirtualOutputFrame, raw_x: f32, raw_y: f32, cfg: &StickConfig) {
    let (x, y) = process_stick(raw_x, raw_y, cfg);
    match cfg.output_mode {
        StickOutputMode::LeftStick => {
            frame.left_stick_x = (frame.left_stick_x + x).clamp(-1.0, 1.0);
            frame.left_stick_y = (frame.left_stick_y + y).clamp(-1.0, 1.0);
        }
        StickOutputMode::RightStick => {
            frame.right_stick_x = (frame.right_stick_x + x).clamp(-1.0, 1.0);
            frame.right_stick_y = (frame.right_stick_y + y).clamp(-1.0, 1.0);
        }
        StickOutputMode::Mouse => {
            frame.mouse_delta_x += x * cfg.mouse_speed;
            frame.mouse_delta_y += -y * cfg.mouse_speed;
        }
        StickOutputMode::WasdKeys => {
            let thresh = cfg.digital_threshold.clamp(0.1, 0.9);
            if y > thresh {
                frame.held_keys.insert(KeyCode::W);
            }
            if y < -thresh {
                frame.held_keys.insert(KeyCode::S);
            }
            if x < -thresh {
                frame.held_keys.insert(KeyCode::A);
            }
            if x > thresh {
                frame.held_keys.insert(KeyCode::D);
            }
        }
        StickOutputMode::Disabled => {}
    }
}

fn apply_trigger(frame: &mut VirtualOutputFrame, raw: f32, cfg: &TriggerConfig) {
    let v = process_trigger(raw, cfg);
    match cfg.output_mode {
        TriggerOutputMode::LeftTrigger => frame.left_trigger = frame.left_trigger.max(v),
        TriggerOutputMode::RightTrigger => frame.right_trigger = frame.right_trigger.max(v),
        TriggerOutputMode::MouseLeft => {
            if v > 0.25 {
                frame.held_mouse_buttons.insert(MouseButton::Left);
            }
        }
        TriggerOutputMode::MouseRight => {
            if v > 0.25 {
                frame.held_mouse_buttons.insert(MouseButton::Right);
            }
        }
        TriggerOutputMode::Disabled => {}
    }
}
