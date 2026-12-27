use crate::model::{StickConfig, TriggerConfig};

/// Apply radial inner and outer deadzone to a normalized stick vector `[-1.0, 1.0]`.
pub fn process_stick(raw_x: f32, raw_y: f32, cfg: &StickConfig) -> (f32, f32) {
    let x = raw_x.clamp(-1.0, 1.0);
    let y = raw_y.clamp(-1.0, 1.0);

    let mag = (x * x + y * y).sqrt();
    let inner = cfg.inner_deadzone.clamp(0.0, 0.75);
    let outer = cfg.outer_deadzone.clamp(inner + 0.05, 1.0);

    if mag <= inner || mag < 1e-6 {
        return (0.0, 0.0);
    }

    let scaled = ((mag - inner) / (outer - inner)).clamp(0.0, 1.0);
    let dir_x = x / mag;
    let dir_y = y / mag;
    ((dir_x * scaled).clamp(-1.0, 1.0), (dir_y * scaled).clamp(-1.0, 1.0))
}

/// Apply trigger deadzone to a normalized trigger pull `[0.0, 1.0]`.
pub fn process_trigger(raw: f32, cfg: &TriggerConfig) -> f32 {
    let val = raw.clamp(0.0, 1.0);
    let dead = cfg.deadzone.clamp(0.0, 0.7);
    if val <= dead {
        return 0.0;
    }
    ((val - dead) / (1.0 - dead)).clamp(0.0, 1.0)
}
