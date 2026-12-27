import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../theme/app_theme.dart';

/// Displays the connected controller's outline with live glowing button highlights,
/// moving thumbstick indicators, and analog trigger meters.
/// Uses the custom transparent Google Stadia PNG outline when a Stadia controller is active,
/// and a clean matching vector outline for other controller types.
class ControllerOutlineView extends StatelessWidget {
  final DeviceInfo? device;
  final ControllerInputState input;
  final bool isConverting;
  final bool interactiveTestMode;
  final ValueChanged<String>? onToggleTestButton;

  const ControllerOutlineView({
    super.key,
    required this.device,
    required this.input,
    required this.isConverting,
    this.interactiveTestMode = false,
    this.onToggleTestButton,
  });

  static const double _stadiaAspect = 960 / 617;

  // Normalized (x, y, rx, ry) hotspot coordinates calibrated to `assets/controllers/stadia_outline.png`
  static const Map<String, ({double x, double y, double r, bool pill})> _stadiaSpots = {
    LogicalButton.leftBumper: (x: 0.220, y: 0.055, r: 0.055, pill: true),
    LogicalButton.rightBumper: (x: 0.780, y: 0.055, r: 0.055, pill: true),
    LogicalButton.dpadUp: (x: 0.221, y: 0.185, r: 0.028, pill: false),
    LogicalButton.dpadDown: (x: 0.221, y: 0.335, r: 0.028, pill: false),
    LogicalButton.dpadLeft: (x: 0.172, y: 0.260, r: 0.028, pill: false),
    LogicalButton.dpadRight: (x: 0.270, y: 0.260, r: 0.028, pill: false),
    LogicalButton.back: (x: 0.388, y: 0.148, r: 0.032, pill: true),
    LogicalButton.start: (x: 0.611, y: 0.148, r: 0.032, pill: true),
    LogicalButton.assistant: (x: 0.426, y: 0.263, r: 0.029, pill: false),
    LogicalButton.capture: (x: 0.574, y: 0.263, r: 0.029, pill: false),
    LogicalButton.guide: (x: 0.500, y: 0.456, r: 0.044, pill: false),
    LogicalButton.north: (x: 0.786, y: 0.176, r: 0.035, pill: false),
    LogicalButton.west: (x: 0.722, y: 0.265, r: 0.035, pill: false),
    LogicalButton.east: (x: 0.850, y: 0.265, r: 0.035, pill: false),
    LogicalButton.south: (x: 0.786, y: 0.354, r: 0.035, pill: false),
    LogicalButton.leftStick: (x: 0.341, y: 0.456, r: 0.058, pill: false),
    LogicalButton.rightStick: (x: 0.659, y: 0.456, r: 0.058, pill: false),
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final dev = device;
    if (dev == null) {
      return Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: colors.outlineSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bluetooth_searching, size: 40, color: colors.textMuted),
            const SizedBox(height: 10),
            Text(
              'Waiting for a Controller',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pair a Bluetooth controller (like Google Stadia) or plug in via USB cable.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    final isStadia = dev.kind == 'google_stadia';
    final highlightColor = isConverting ? colors.active : colors.accent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: colors.outlineSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isConverting ? colors.active.withValues(alpha: 0.45) : colors.border,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                dev.name,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                dev.vidPidHex,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: colors.textMuted,
                ),
              ),
              const Spacer(),
              if (interactiveTestMode)
                Text(
                  'Click buttons on outline to test',
                  style: TextStyle(color: colors.amber, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460, maxHeight: 280),
                child: AspectRatio(
                  aspectRatio: _stadiaAspect,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final h = constraints.maxHeight;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: isStadia
                                ? Image.asset(
                                    'assets/controllers/stadia_outline.png',
                                    fit: BoxFit.contain,
                                    color: colors.controllerStroke,
                                  )
                                : CustomPaint(
                                    painter: _GenericOutlinePainter(
                                      strokeColor: colors.controllerStroke,
                                    ),
                                  ),
                          ),
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _LiveHighlightPainter(
                                input: input,
                                accent: highlightColor,
                                trackBg: colors.border,
                                spots: _stadiaSpots,
                              ),
                            ),
                          ),
                          if (interactiveTestMode && onToggleTestButton != null)
                            for (final entry in _stadiaSpots.entries)
                              Positioned(
                                left: w * entry.value.x - w * entry.value.r,
                                top: h * entry.value.y - w * entry.value.r,
                                width: w * entry.value.r * 2,
                                height: w * entry.value.r * 2,
                                child: Tooltip(
                                  message: LogicalButton.label(entry.key, controllerKind: dev.kind),
                                  child: MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => onToggleTestButton!(entry.key),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveHighlightPainter extends CustomPainter {
  final ControllerInputState input;
  final Color accent;
  final Color trackBg;
  final Map<String, ({double x, double y, double r, bool pill})> spots;

  _LiveHighlightPainter({
    required this.input,
    required this.accent,
    required this.trackBg,
    required this.spots,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Live L2 / R2 analog trigger bars hovering cleanly above the left & right shoulders
    _drawTriggerArc(canvas, Offset(w * 0.220, h * 0.012), w * 0.13, input.leftTrigger);
    _drawTriggerArc(canvas, Offset(w * 0.780, h * 0.012), w * 0.13, input.rightTrigger);

    // 2. Highlight every pressed button right on top of the outline
    for (final entry in spots.entries) {
      final btn = entry.key;
      final s = entry.value;
      final pressed = input.buttons.contains(btn);
      if (!pressed) continue;

      final center = Offset(w * s.x, h * s.y);
      final rad = w * s.r;

      if (s.pill) {
        final rect = Rect.fromCenter(center: center, width: rad * 2.1, height: rad * 0.85);
        final rrect = RRect.fromRectAndRadius(rect, Radius.circular(rad * 0.45));
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = accent.withValues(alpha: 0.42)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        canvas.drawRRect(rrect, Paint()..color = accent.withValues(alpha: 0.65));
      } else {
        canvas.drawCircle(
          center,
          rad * 1.18,
          Paint()
            ..color = accent.withValues(alpha: 0.42)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
        canvas.drawCircle(center, rad * 0.92, Paint()..color = accent.withValues(alpha: 0.68));
      }
    }

    // 3. Live moving Left & Right analog stick indicators inside the stick wells
    _drawStickDot(
      canvas,
      Offset(w * 0.341, h * 0.456),
      w * 0.048,
      input.leftStickX,
      input.leftStickY,
      input.buttons.contains(LogicalButton.leftStick),
    );
    _drawStickDot(
      canvas,
      Offset(w * 0.659, h * 0.456),
      w * 0.048,
      input.rightStickX,
      input.rightStickY,
      input.buttons.contains(LogicalButton.rightStick),
    );
  }

  void _drawTriggerArc(Canvas canvas, Offset center, double width, double value) {
    final v = value.clamp(0.0, 1.0);
    if (v < 0.02) return;
    final bg = Rect.fromCenter(center: center, width: width, height: 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bg, const Radius.circular(3)),
      Paint()..color = trackBg,
    );
    final fill = Rect.fromLTWH(bg.left, bg.top, bg.width * v, bg.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(fill, const Radius.circular(3)),
      Paint()
        ..color = accent
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 4),
    );
  }

  void _drawStickDot(
    Canvas canvas,
    Offset center,
    double travelRadius,
    double sx,
    double sy,
    bool clicked,
  ) {
    final moved = sx.abs() > 0.04 || sy.abs() > 0.04;
    final pos = Offset(
      center.dx + sx.clamp(-1.0, 1.0) * travelRadius,
      center.dy - sy.clamp(-1.0, 1.0) * travelRadius,
    );
    if (moved) {
      canvas.drawLine(
        center,
        pos,
        Paint()
          ..color = accent.withValues(alpha: 0.75)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        pos,
        travelRadius * 0.55,
        Paint()
          ..color = accent.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawCircle(pos, travelRadius * 0.36, Paint()..color = accent);
    } else if (!clicked) {
      // Subtle center resting pip so the user can see stick tracking is live
      canvas.drawCircle(center, 3.5, Paint()..color = accent.withValues(alpha: 0.35));
    }
  }

  @override
  bool shouldRepaint(covariant _LiveHighlightPainter old) =>
      old.input != input || old.accent != accent || old.trackBg != trackBg;
}

/// Clean fallback controller vector outline for non-Stadia controllers (Xbox, PlayStation, Switch, Generic).
class _GenericOutlinePainter extends CustomPainter {
  final Color strokeColor;

  _GenericOutlinePainter({required this.strokeColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeJoin = StrokeJoin.round;

    final body = Path()
      ..moveTo(w * 0.22, h * 0.08)
      ..quadraticBezierTo(w * 0.50, h * 0.03, w * 0.78, h * 0.08)
      ..quadraticBezierTo(w * 0.92, h * 0.16, w * 0.96, h * 0.55)
      ..quadraticBezierTo(w * 0.98, h * 0.95, w * 0.84, h * 0.96)
      ..quadraticBezierTo(w * 0.74, h * 0.95, w * 0.68, h * 0.63)
      ..quadraticBezierTo(w * 0.50, h * 0.59, w * 0.32, h * 0.63)
      ..quadraticBezierTo(w * 0.26, h * 0.95, w * 0.16, h * 0.96)
      ..quadraticBezierTo(w * 0.02, h * 0.95, w * 0.04, h * 0.55)
      ..quadraticBezierTo(w * 0.08, h * 0.16, w * 0.22, h * 0.08)
      ..close();
    canvas.drawPath(body, paint);

    // Sticks
    canvas.drawCircle(Offset(w * 0.341, h * 0.456), w * 0.068, paint);
    canvas.drawCircle(Offset(w * 0.659, h * 0.456), w * 0.068, paint);
    // Guide
    canvas.drawCircle(Offset(w * 0.500, h * 0.456), w * 0.038, paint);
    // Face buttons
    for (final p in [
      Offset(w * 0.786, h * 0.176),
      Offset(w * 0.722, h * 0.265),
      Offset(w * 0.850, h * 0.265),
      Offset(w * 0.786, h * 0.354),
    ]) {
      canvas.drawCircle(p, w * 0.030, paint);
    }
    // D-pad cross
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.221, h * 0.260), width: w * 0.13, height: h * 0.07),
        const Radius.circular(6),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.221, h * 0.260), width: w * 0.045, height: h * 0.21),
        const Radius.circular(6),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _GenericOutlinePainter old) => old.strokeColor != strokeColor;
}
