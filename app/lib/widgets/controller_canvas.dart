import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../theme/app_theme.dart';

/// Interactive visual controller blueprint supporting Google Stadia (with Assistant & Capture),
/// Xbox, PlayStation DualShock/DualSense, Switch Pro, and Generic HID layouts.
/// Shows real-time pressed buttons, analog stick deflections, trigger fills, and clickable bindings.
class ControllerCanvas extends StatelessWidget {
  final String controllerKind;
  final ShiftLayerModel activeLayer;
  final ShiftLayerModel baseLayer;
  final ControllerInputState inputState;
  final String selectedButton;
  final ValueChanged<String> onSelectButton;

  const ControllerCanvas({
    super.key,
    required this.controllerKind,
    required this.activeLayer,
    required this.baseLayer,
    required this.inputState,
    required this.selectedButton,
    required this.onSelectButton,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.fromHex(activeLayer.colorHex);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final canvasW = w.clamp(420.0, 860.0);
        final canvasH = (canvasW * 0.62).clamp(280.0, h.clamp(280.0, 520.0));

        return Center(
          child: SizedBox(
            width: canvasW,
            height: canvasH,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ControllerSilhouettePainter(
                      accent: accent,
                      input: inputState,
                      controllerKind: controllerKind,
                    ),
                  ),
                ),
                // Left & Right Trigger indicators (top shoulders)
                _hotspot(canvasW, canvasH, 0.22, 0.08, LogicalButton.leftTriggerBtn, accent,
                    pill: true),
                _hotspot(canvasW, canvasH, 0.78, 0.08, LogicalButton.rightTriggerBtn, accent,
                    pill: true),
                // Left & Right Bumpers
                _hotspot(canvasW, canvasH, 0.24, 0.20, LogicalButton.leftBumper, accent,
                    pill: true),
                _hotspot(canvasW, canvasH, 0.76, 0.20, LogicalButton.rightBumper, accent,
                    pill: true),
                // D-Pad cluster
                _hotspot(canvasW, canvasH, 0.24, 0.36, LogicalButton.dpadUp, accent, size: 32),
                _hotspot(canvasW, canvasH, 0.24, 0.52, LogicalButton.dpadDown, accent, size: 32),
                _hotspot(canvasW, canvasH, 0.175, 0.44, LogicalButton.dpadLeft, accent, size: 32),
                _hotspot(canvasW, canvasH, 0.305, 0.44, LogicalButton.dpadRight, accent, size: 32),
                // Face buttons (A/B/X/Y or Cross/Circle/Square/Triangle)
                _hotspot(canvasW, canvasH, 0.76, 0.35, LogicalButton.north, accent, size: 36),
                _hotspot(canvasW, canvasH, 0.76, 0.53, LogicalButton.south, accent, size: 36),
                _hotspot(canvasW, canvasH, 0.695, 0.44, LogicalButton.west, accent, size: 36),
                _hotspot(canvasW, canvasH, 0.825, 0.44, LogicalButton.east, accent, size: 36),
                // Center cluster: Back/Options, Guide/Stadia, Start/Menu
                _hotspot(canvasW, canvasH, 0.41, 0.35, LogicalButton.back, accent, size: 32),
                _hotspot(canvasW, canvasH, 0.50, 0.45, LogicalButton.guide, accent, size: 42),
                _hotspot(canvasW, canvasH, 0.59, 0.35, LogicalButton.start, accent, size: 32),
                // Bonus buttons (Google Stadia Assistant & Capture / DualSense Mute & Create)
                _hotspot(canvasW, canvasH, 0.425, 0.55, LogicalButton.assistant, accent,
                    pill: true),
                _hotspot(canvasW, canvasH, 0.575, 0.55, LogicalButton.capture, accent, pill: true),
                // Stick Clicks (L3 / R3)
                _hotspot(canvasW, canvasH, 0.37, 0.72, LogicalButton.leftStick, accent, size: 46),
                _hotspot(canvasW, canvasH, 0.63, 0.72, LogicalButton.rightStick, accent, size: 46),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _hotspot(
    double canvasW,
    double canvasH,
    double nx,
    double ny,
    String btnId,
    Color accent, {
    double size = 38,
    bool pill = false,
  }) {
    final isSelected = selectedButton == btnId;
    final isPressed = inputState.buttons.contains(btnId) ||
        (btnId == LogicalButton.leftTriggerBtn && inputState.leftTrigger > 0.15) ||
        (btnId == LogicalButton.rightTriggerBtn && inputState.rightTrigger > 0.15);

    final binding = activeLayer.buttons[btnId] ?? baseLayer.buttons[btnId];
    final label = LogicalButton.label(btnId, controllerKind: controllerKind);
    final mappedText = binding?.summary() ?? '1:1';

    final w = pill ? 84.0 : size;
    final h = pill ? 28.0 : size;

    return Positioned(
      left: canvasW * nx - w / 2,
      top: canvasH * ny - h / 2,
      child: Tooltip(
        message: '$label → $mappedText (Click to remap)',
        child: InkWell(
          borderRadius: BorderRadius.circular(pill ? 14 : w / 2),
          onTap: () => onSelectButton(btnId),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: isPressed
                  ? accent
                  : isSelected
                      ? accent.withValues(alpha: 0.25)
                      : AppColors.surfaceElevated.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(pill ? 14 : w / 2),
              border: Border.all(
                color: isPressed
                    ? Colors.white
                    : isSelected
                        ? accent
                        : AppColors.border,
                width: isSelected || isPressed ? 2.0 : 1.2,
              ),
              boxShadow: isPressed || isSelected
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: isPressed ? 0.65 : 0.35),
                        blurRadius: isPressed ? 14 : 8,
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: pill ? 10 : 11,
                        fontWeight: FontWeight.w700,
                        color: isPressed ? Colors.black : AppColors.textPrimary,
                      ),
                    ),
                    if (binding != null &&
                        binding.actions.isNotEmpty &&
                        binding.actions.first.type != 'gamepad_button')
                      Text(
                        mappedText,
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                          color: isPressed ? Colors.black87 : accent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ControllerSilhouettePainter extends CustomPainter {
  final Color accent;
  final ControllerInputState input;
  final String controllerKind;

  _ControllerSilhouettePainter({
    required this.accent,
    required this.input,
    required this.controllerKind,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Ergonomic controller body path (inspired by Google Stadia / DualSense symmetry)
    final body = Path()
      ..moveTo(w * 0.22, h * 0.22)
      ..quadraticBezierTo(w * 0.50, h * 0.14, w * 0.78, h * 0.22)
      ..quadraticBezierTo(w * 0.90, h * 0.28, w * 0.93, h * 0.56)
      ..quadraticBezierTo(w * 0.95, h * 0.88, w * 0.81, h * 0.92)
      ..quadraticBezierTo(w * 0.71, h * 0.92, w * 0.66, h * 0.76)
      ..quadraticBezierTo(w * 0.50, h * 0.70, w * 0.34, h * 0.76)
      ..quadraticBezierTo(w * 0.29, h * 0.92, w * 0.19, h * 0.92)
      ..quadraticBezierTo(w * 0.05, h * 0.88, w * 0.07, h * 0.56)
      ..quadraticBezierTo(w * 0.10, h * 0.28, w * 0.22, h * 0.22)
      ..close();

    final bodyFill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF1C2538),
          const Color(0xFF101624),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final bodyStroke = Paint()
      ..color = accent.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawShadow(body, accent.withValues(alpha: 0.25), 18, false);
    canvas.drawPath(body, bodyFill);
    canvas.drawPath(body, bodyStroke);

    // Trigger live analog fill bars above L2 / R2
    _drawTriggerBar(canvas, Offset(w * 0.22, h * 0.025), w * 0.13, input.leftTrigger);
    _drawTriggerBar(canvas, Offset(w * 0.78, h * 0.025), w * 0.13, input.rightTrigger);

    // Live analog stick wells + moving deflection dots
    _drawStickWell(
      canvas,
      Offset(w * 0.37, h * 0.72),
      h * 0.125,
      input.leftStickX,
      input.leftStickY,
    );
    _drawStickWell(
      canvas,
      Offset(w * 0.63, h * 0.72),
      h * 0.125,
      input.rightStickX,
      input.rightStickY,
    );
  }

  void _drawTriggerBar(Canvas canvas, Offset center, double width, double value) {
    final rect = Rect.fromCenter(center: center, width: width, height: 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()..color = AppColors.border,
    );
    if (value > 0.01) {
      final fillRect = Rect.fromLTWH(rect.left, rect.top, rect.width * value.clamp(0, 1), rect.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(fillRect, const Radius.circular(3)),
        Paint()..color = accent,
      );
    }
  }

  void _drawStickWell(Canvas canvas, Offset center, double radius, double sx, double sy) {
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF0B101C));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final dot = Offset(
      center.dx + sx.clamp(-1, 1) * (radius * 0.7),
      center.dy - sy.clamp(-1, 1) * (radius * 0.7),
    );
    if (sx.abs() > 0.04 || sy.abs() > 0.04) {
      canvas.drawLine(
        center,
        dot,
        Paint()
          ..color = accent.withValues(alpha: 0.7)
          ..strokeWidth = 2,
      );
      canvas.drawCircle(dot, 6, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(covariant _ControllerSilhouettePainter old) =>
      old.input != input || old.accent != accent || old.controllerKind != controllerKind;
}
