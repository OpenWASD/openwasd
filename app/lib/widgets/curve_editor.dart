import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../theme/app_theme.dart';

/// Interactive analog response curve graph with shaded inner/outer deadzone bands
/// and a real-time input-to-output deflection marker.
class ResponseCurveChart extends StatelessWidget {
  final StickConfigModel config;
  final double liveMagnitude;
  final Color accent;

  const ResponseCurveChart({
    super.key,
    required this.config,
    required this.liveMagnitude,
    this.accent = AppColors.cyan,
  });

  static double evalCurve(double t, String preset) {
    final c = t.clamp(0.0, 1.0);
    switch (preset) {
      case 'smooth':
        return c * c * (3 - 2 * c);
      case 'aggressive':
        return math.pow(c, 0.65).toDouble();
      case 'delayed':
        return math.pow(c, 1.85).toDouble();
      case 'precision':
        return 0.35 * c + 0.65 * math.pow(c, 2.6).toDouble();
      default:
        return c;
    }
  }

  static double evalFull(double rawMag, StickConfigModel cfg) {
    final inner = cfg.innerDeadzone.clamp(0.0, 0.75);
    final outer = cfg.outerDeadzone.clamp(inner + 0.05, 1.0);
    if (rawMag <= inner) return 0;
    final norm = ((rawMag - inner) / (outer - inner)).clamp(0.0, 1.0);
    return (evalCurve(norm, cfg.curve) * cfg.sensitivity).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 170,
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(12),
      child: CustomPaint(
        size: Size.infinite,
        painter: _CurvePainter(config: config, liveMag: liveMagnitude, accent: accent),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  final StickConfigModel config;
  final double liveMag;
  final Color accent;

  _CurvePainter({required this.config, required this.liveMag, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Subtle 4x4 grid
    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final gx = w * i / 4;
      final gy = h * i / 4;
      canvas.drawLine(Offset(gx, 0), Offset(gx, h), gridPaint);
      canvas.drawLine(Offset(0, gy), Offset(w, gy), gridPaint);
    }

    // Inner deadzone shaded zone
    final innerW = w * config.innerDeadzone.clamp(0.0, 0.75);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, innerW, h),
      Paint()..color = AppColors.coral.withValues(alpha: 0.14),
    );

    // Outer saturation shaded zone
    final outerX = w * config.outerDeadzone.clamp(0.1, 1.0);
    canvas.drawRect(
      Rect.fromLTWH(outerX, 0, w - outerX, h),
      Paint()..color = AppColors.amber.withValues(alpha: 0.12),
    );

    // Linear reference diagonal
    canvas.drawLine(
      Offset(0, h),
      Offset(w, 0),
      Paint()
        ..color = AppColors.textMuted.withValues(alpha: 0.25)
        ..strokeWidth = 1,
    );

    // Response curve path
    final path = Path();
    const steps = 64;
    for (var i = 0; i <= steps; i++) {
      final xNorm = i / steps;
      final yNorm = ResponseCurveChart.evalFull(xNorm, config);
      final px = xNorm * w;
      final py = h - yNorm * h;
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Live deflection indicator dot
    final lx = liveMag.clamp(0.0, 1.0);
    final ly = ResponseCurveChart.evalFull(lx, config);
    final dot = Offset(lx * w, h - ly * h);
    canvas.drawCircle(dot, 6, Paint()..color = Colors.white);
    canvas.drawCircle(dot, 4, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) =>
      old.config != config || old.liveMag != liveMag || old.accent != accent;
}
