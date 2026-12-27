import 'package:flutter/material.dart';

/// Semantic color palette supporting both the default Dark mode and the
/// Light mode matched to the OpenWASD website (https://www.openwasd.com):
/// pure & warm whites (#F6F6F4 / #FFFFFF), graphite ink (#17181C), and Signal Orange (#F45100).
class AppPalette extends ThemeExtension<AppPalette> {
  final Color bg;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color accent;
  final Color active;
  final Color amber;
  final Color coral;
  final Color textPrimary;
  final Color textMuted;
  final Color outlineSurface;
  final Color controllerStroke;

  const AppPalette({
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.accent,
    required this.active,
    required this.amber,
    required this.coral,
    required this.textPrimary,
    required this.textMuted,
    required this.outlineSurface,
    required this.controllerStroke,
  });

  static const dark = AppPalette(
    bg: Color(0xFF0A0E17),
    surface: Color(0xFF121826),
    surfaceElevated: Color(0xFF1A2234),
    border: Color(0xFF263149),
    accent: Color(0xFF06B6D4),
    active: Color(0xFF10B981),
    amber: Color(0xFFF59E0B),
    coral: Color(0xFFEF4444),
    textPrimary: Color(0xFFF1F5F9),
    textMuted: Color(0xFF94A3B8),
    outlineSurface: Color(0x80121826),
    controllerStroke: Color(0xE0F1F5F9),
  );

  static const light = AppPalette(
    bg: Color(0xFFF6F6F4),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEDEDEB),
    border: Color(0xFFDCDDD8),
    accent: Color(0xFFF45100),
    active: Color(0xFF0F9D68),
    amber: Color(0xFFD97706),
    coral: Color(0xFFDC2626),
    textPrimary: Color(0xFF17181C),
    textMuted: Color(0xFF6B707B),
    outlineSurface: Color(0xFFFFFFFF),
    controllerStroke: Color(0xFF17181C),
  );

  static AppPalette of(BuildContext context) {
    return Theme.of(context).extension<AppPalette>() ?? dark;
  }

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? accent,
    Color? active,
    Color? amber,
    Color? coral,
    Color? textPrimary,
    Color? textMuted,
    Color? outlineSurface,
    Color? controllerStroke,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      active: active ?? this.active,
      amber: amber ?? this.amber,
      coral: coral ?? this.coral,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      outlineSurface: outlineSurface ?? this.outlineSurface,
      controllerStroke: controllerStroke ?? this.controllerStroke,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      active: Color.lerp(active, other.active, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      coral: Color.lerp(coral, other.coral, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      outlineSurface: Color.lerp(outlineSurface, other.outlineSurface, t)!,
      controllerStroke: Color.lerp(controllerStroke, other.controllerStroke, t)!,
    );
  }
}

class AppTheme {
  static ThemeData dark() {
    const p = AppPalette.dark;
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: p.bg,
      colorScheme: ColorScheme.dark(
        primary: p.accent,
        secondary: p.active,
        tertiary: p.amber,
        surface: p.surface,
        error: p.coral,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      dividerColor: p.border,
      extensions: const [AppPalette.dark],
    );
  }

  static ThemeData light() {
    const p = AppPalette.light;
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: p.bg,
      colorScheme: ColorScheme.light(
        primary: p.accent,
        secondary: p.active,
        tertiary: p.amber,
        surface: p.surface,
        onSurface: p.textPrimary,
        error: p.coral,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: p.textPrimary,
        displayColor: p.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      dividerColor: p.border,
      extensions: const [AppPalette.light],
    );
  }
}
