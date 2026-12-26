use crate::curves::{process_stick, process_trigger};
use crate::model::{
    ActivatorMode, ButtonBinding, ControllerInputState, KeyCode, LogicalAxis, LogicalButton,
    MacroStep, MouseButton, OutputAction, RemapProfile, ShiftLayer, StickConfig, StickOutputMode,
    TriggerConfig, TriggerOutputMode, VirtualOutputFrame,
};
use std::collections::{BTreeMap, BTreeSet};

#[derive(Debug, Clone)]
struct ActiveMacro {
    steps: Vec<MacroStep>,
    step_index: usize,
    elapsed_in_step_ms: u32,
}

/// Stateful real-time controller remapper.
/// Evaluates shift layers, toggle latches, turbo pulses, timed macros, stick curves, and triggers.
#[derive(Debug, Default)]
pub struct RemapEngine {
    prev_buttons: BTreeSet<LogicalButton>,
    /// Buttons currently latched ON via `ActivatorMode::Toggle`.
    toggle_states: BTreeMap<(u8, LogicalButton), bool>,
    /// Elapsed hold duration per button for Turbo pulsing.
    turbo_timers_ms: BTreeMap<(u8, LogicalButton), u32>,
    /// Toggle-activated persistent shift layer (`None` = Layer 0 unless held).
    toggled_shift_layer: Option<u8>,
    /// Currently running timed macro sequences.
    running_macros: Vec<ActiveMacro>,
}

impl RemapEngine {
    pub fn new() -> Self {
        Self::default()
    }

    /// Reset all transient latches, turbo counters, and running macros (e.g. on profile switch).
    pub fn reset(&mut self) {
        self.prev_buttons.clear();
        self.toggle_states.clear();
        self.turbo_timers_ms.clear();
        self.toggled_shift_layer = None;
        self.running_macros.clear();
    }

    /// Process a single physical controller snapshot over elapsed `dt_ms` milliseconds
    /// and produce the virtual output frame (Xbox 360 / DS4 + Keyboard + Mouse).
    pub fn tick(
        &mut self,
        profile: &RemapProfile,
        input: &ControllerInputState,
        dt_ms: u32,
    ) -> VirtualOutputFrame {
        let dt = dt_ms.max(1);
        let active_layer_idx = self.resolve_active_layer(profile, input);
        let layer = profile.layer(active_layer_idx);

        let mut frame = VirtualOutputFrame {
            active_layer: active_layer_idx,
            ..Default::default()
        };

        // 1. Evaluate all mapped buttons on the active layer (falling back to layer 0 if unmapped on shift layer)
        let base_layer = profile.layer(0);
        for &btn in LogicalButton::all() {
            let binding = layer
                .buttons
                .get(&btn)
                .or_else(|| base_layer.buttons.get(&btn));

            let Some(binding) = binding else {
                // Default 1:1 passthrough for standard buttons if no explicit binding exists
                if input.is_pressed(btn) {
                    frame.gamepad_buttons.insert(btn);
                }
                continue;
            };

            let is_down = input.is_pressed(btn);
            let was_down = self.prev_buttons.contains(&btn);
            let just_pressed = is_down && !was_down;

            let key = (active_layer_idx, btn);
            let active = self.evaluate_activator(key, binding, is_down, just_pressed, dt);

            for action in &binding.actions {
                match action {
                    OutputAction::ShiftLayer { .. } => {
                        // Already handled in `resolve_active_layer`
                    }
                    OutputAction::Macro { steps } => {
                        if just_pressed && !steps.is_empty() {
                            self.running_macros.push(ActiveMacro {
                                steps: steps.clone(),
                                step_index: 0,
                                elapsed_in_step_ms: 0,
                            });
                        }
                    }
                    _ => {
                        if active {
                            apply_output_action(&mut frame, action);
                        }
                    }
                }
            }
        }

        // 2. Advance & emit any running macro sequences
        self.advance_macros(&mut frame, dt);

        // 3. Process analog sticks (deadzone, response curve, mouse/WASD/gamepad output)
        apply_stick(
            &mut frame,
            input.left_stick_x,
            input.left_stick_y,
            &layer.left_stick,
        );
        apply_stick(
            &mut frame,
            input.right_stick_x,
            input.right_stick_y,
            &layer.right_stick,
        );

        // 4. Process analog triggers (deadzone, hair-trigger, mouse/key/gamepad output)
        apply_trigger(&mut frame, input.left_trigger, &layer.left_trigger);
        apply_trigger(&mut frame, input.right_trigger, &layer.right_trigger);

        self.prev_buttons = input.buttons.clone();
        frame
    }

    fn resolve_active_layer(&mut self, profile: &RemapProfile, input: &ControllerInputState) -> u8 {
        let base_layer: &ShiftLayer = profile.layer(0);
        let mut held_layer: Option<u8> = None;

        for (&btn, binding) in &base_layer.buttons {
            let is_down = input.is_pressed(btn);
            let was_down = self.prev_buttons.contains(&btn);
            let just_pressed = is_down && !was_down;

            for action in &binding.actions {
                if let OutputAction::ShiftLayer { layer, toggle } = *action {
                    let target_layer = layer.min(3);
                    if toggle {
                        if just_pressed {
                            if self.toggled_shift_layer == Some(target_layer) {
                                self.toggled_shift_layer = None;
                            } else {
                                self.toggled_shift_layer = Some(target_layer);
                            }
                        }
                    } else if is_down {
                        held_layer = Some(target_layer);
                    }
                }
            }
        }

        held_layer.or(self.toggled_shift_layer).unwrap_or(0)
    }

    fn evaluate_activator(
        &mut self,
        key: (u8, LogicalButton),
        binding: &ButtonBinding,
        is_down: bool,
        just_pressed: bool,
        dt_ms: u32,
    ) -> bool {
        match binding.activator {
            ActivatorMode::Normal => is_down,
            ActivatorMode::Toggle => {
                if just_pressed {
                    let entry = self.toggle_states.entry(key).or_insert(false);
                    *entry = !*entry;
                }
                *self.toggle_states.get(&key).unwrap_or(&false)
            }
            ActivatorMode::Turbo { interval_ms } => {
                let half_period = interval_ms.max(15);
                if !is_down {
                    self.turbo_timers_ms.remove(&key);
                    return false;
                }
                let elapsed = self.turbo_timers_ms.entry(key).or_insert(0);
                let pulse_on = (*elapsed / half_period) % 2 == 0;
                *elapsed = elapsed.saturating_add(dt_ms);
                pulse_on
            }
        }
    }

    fn advance_macros(&mut self, frame: &mut VirtualOutputFrame, dt_ms: u32) {
        let mut idx = 0;
        while idx < self.running_macros.len() {
            let m = &mut self.running_macros[idx];
            if m.step_index >= m.steps.len() {
                self.running_macros.swap_remove(idx);
                continue;
            }

            let step = &m.steps[m.step_index];
            let hold = step.hold_ms.max(1);
            let total = hold.saturating_add(step.delay_after_ms);

            if m.elapsed_in_step_ms < hold {
                apply_output_action(frame, &step.action);
            }

            m.elapsed_in_step_ms = m.elapsed_in_step_ms.saturating_add(dt_ms);
            if m.elapsed_in_step_ms >= total {
                m.step_index += 1;
                m.elapsed_in_step_ms = 0;
            }

            if m.step_index >= m.steps.len() {
                self.running_macros.swap_remove(idx);
            } else {
                idx += 1;
            }
        }
    }
}

fn apply_output_action(frame: &mut VirtualOutputFrame, action: &OutputAction) {
    match action {
        OutputAction::GamepadButton { button } => {
            frame.gamepad_buttons.insert(*button);
        }
        OutputAction::GamepadTrigger { axis, value } => {
            let v = value.clamp(0.0, 1.0);
            match axis {
                LogicalAxis::LeftTrigger => frame.left_trigger = frame.left_trigger.max(v),
                LogicalAxis::RightTrigger => frame.right_trigger = frame.right_trigger.max(v),
                _ => {}
            }
        }
        OutputAction::Key { key } => {
            frame.held_keys.insert(key.clone());
        }
        OutputAction::KeyChord { keys } => {
            for k in keys {
                frame.held_keys.insert(k.clone());
            }
        }
        OutputAction::MouseButton { button } => {
            frame.held_mouse_buttons.insert(*button);
        }
        OutputAction::MouseScroll { delta_y } => {
            frame.mouse_scroll_y += *delta_y;
        }
        OutputAction::ShiftLayer { .. } | OutputAction::Macro { .. } | OutputAction::Disabled => {}
    }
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
            // Screen Y increases downward while normalized stick Y increases upward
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
        StickOutputMode::ArrowKeys => {
            let thresh = cfg.digital_threshold.clamp(0.1, 0.9);
            if y > thresh {
                frame.held_keys.insert(KeyCode::ArrowUp);
            }
            if y < -thresh {
                frame.held_keys.insert(KeyCode::ArrowDown);
            }
            if x < -thresh {
                frame.held_keys.insert(KeyCode::ArrowLeft);
            }
            if x > thresh {
                frame.held_keys.insert(KeyCode::ArrowRight);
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
        TriggerOutputMode::KeySpace => {
            if v > 0.25 {
                frame.held_keys.insert(KeyCode::Space);
            }
        }
        TriggerOutputMode::Disabled => {}
    }
}
