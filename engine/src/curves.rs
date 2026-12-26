use crate::model::{ResponseCurvePreset, StickConfig, TriggerConfig};

/// Apply radial inner/outer deadzone, response curve preset, sensitivity, and axis inversions.
/// Returns processed `(x, y)` clamped to `[-1.0, 1.0]`.
pub fn process_stick(raw_x: f32, raw_y: f32, cfg: &StickConfig) -> (f32, f32) {
    let mut x = raw_x.clamp(-1.0, 1.0);
    let mut y = raw_y.clamp(-1.0, 1.0);

    if cfg.invert_x {
        x = -x;
    }
    if cfg.invert_y {
        y = -y;
    }

    let mag = (x * x + y * y).sqrt();
    let inner = cfg.inner_deadzone.clamp(0.0, 0.75);
    let outer = cfg.outer_deadzone.clamp(inner + 0.05, 1.0);

    if mag <= inner || mag < 1e-6 {
        return (0.0, 0.0);
    }

    let normalized = ((mag - inner) / (outer - inner)).clamp(0.0, 1.0);
    let curved = eval_curve(normalized, cfg.curve);
    let scaled = (curved * cfg.sensitivity.clamp(0.1, 4.0)).clamp(0.0, 1.0);

    let dir_x = x / mag;
    let dir_y = y / mag;
    ((dir_x * scaled).clamp(-1.0, 1.0), (dir_y * scaled).clamp(-1.0, 1.0))
}

/// Evaluate a response curve in `[0.0, 1.0] -> [0.0, 1.0]`.
pub fn eval_curve(t: f32, preset: ResponseCurvePreset) -> f32 {
    let t = t.clamp(0.0, 1.0);
    match preset {
        ResponseCurvePreset::Linear => t,
        // Gentle center, smooth ramp (classic S-curve)
        ResponseCurvePreset::Smooth => t * t * (3.0 - 2.0 * t),
        // Fast initial response (concave curve, great for twitch aiming)
        ResponseCurvePreset::Aggressive => t.powf(0.65),
        // Slow micro-adjustments near center, fast acceleration near edge
        ResponseCurvePreset::Delayed => t.powf(1.85),
        // High precision near center for sniping / fine aiming
        ResponseCurvePreset::Precision => 0.35 * t + 0.65 * t.powf(2.6),
    }
}

/// Apply deadzone, full-pull saturation, and optional digital hair-trigger snap.
pub fn process_trigger(raw: f32, cfg: &TriggerConfig) -> f32 {
    let val = raw.clamp(0.0, 1.0);
    let dead = cfg.deadzone.clamp(0.0, 0.7);
    if val <= dead {
        return 0.0;
    }
    if cfg.hair_trigger {
        return 1.0;
    }
    let full = cfg.full_pull_threshold.clamp(dead + 0.05, 1.0);
    ((val - dead) / (full - dead)).clamp(0.0, 1.0)
}
