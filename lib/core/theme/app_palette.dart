import 'package:flutter/material.dart';

/// Brand tokens transcribed from the approved ARVION brand identity sheet
/// (Stage 1) and the light/dark UI system sheet (Stage 2).
///
/// Nothing in the app should hardcode a colour: pull the active palette with
/// `context.palette` so light/dark/system all stay consistent.
@immutable
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.primary,
    required this.primaryPressed,
    required this.onPrimary,
    required this.primarySoft,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.surface,
    required this.elevatedSurface,
    required this.sidebar,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.border,
    required this.divider,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
    required this.shadow,
    required this.chartLine,
    required this.chartFill,
  });

  final Brightness brightness;
  final Color primary;
  final Color primaryPressed;
  final Color onPrimary;
  final Color primarySoft;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color surface;
  final Color elevatedSurface;
  final Color sidebar;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final Color border;
  final Color divider;
  final Color success;
  final Color warning;
  final Color error;
  final Color info;
  final Color shadow;
  final Color chartLine;
  final Color chartFill;

  bool get isDark => brightness == Brightness.dark;

  /// Light mode, as specified on the approved sheet:
  /// Primary #007BFF, Secondary #34C759, Accent #FF9500,
  /// Background #F5F7FA, Surface #FFFFFF.
  static const AppPalette light = AppPalette(
    brightness: Brightness.light,
    primary: Color(0xFF007BFF),
    primaryPressed: Color(0xFF0062CC),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0xFFE6F1FF),
    secondary: Color(0xFF34C759),
    accent: Color(0xFFFF9500),
    background: Color(0xFFF5F7FA),
    surface: Color(0xFFFFFFFF),
    elevatedSurface: Color(0xFFFFFFFF),
    sidebar: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF16233F),
    textSecondary: Color(0xFF5C6B85),
    textDisabled: Color(0xFF9AA6B8),
    border: Color(0xFFE4E9F2),
    divider: Color(0xFFEFF2F7),
    success: Color(0xFF1FA855),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFE5484D),
    info: Color(0xFF007BFF),
    shadow: Color(0x140F1B33),
    chartLine: Color(0xFF1E88FF),
    chartFill: Color(0x33007BFF),
  );

  /// Dark mode, as specified on the approved sheet:
  /// Primary #4DA6FF, Secondary #52D74B, Accent #FF9500,
  /// Text #FFFFFF, Surface #1E1E1E.
  static const AppPalette dark = AppPalette(
    brightness: Brightness.dark,
    primary: Color(0xFF4DA6FF),
    primaryPressed: Color(0xFF2E8FE8),
    onPrimary: Color(0xFF04121F),
    primarySoft: Color(0xFF16283C),
    secondary: Color(0xFF52D74B),
    accent: Color(0xFFFF9500),
    background: Color(0xFF0F1114),
    surface: Color(0xFF1E1E1E),
    elevatedSurface: Color(0xFF262626),
    sidebar: Color(0xFF171717),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA9B2C0),
    textDisabled: Color(0xFF6C7684),
    border: Color(0xFF2E3238),
    divider: Color(0xFF262A30),
    success: Color(0xFF52D74B),
    warning: Color(0xFFFFB020),
    error: Color(0xFFFF6B6B),
    info: Color(0xFF4DA6FF),
    shadow: Color(0x66000000),
    chartLine: Color(0xFF4DA6FF),
    chartFill: Color(0x334DA6FF),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// `context.palette` keeps widget code free of hardcoded colours.
extension AppPaletteX on BuildContext {
  AppPalette get palette => AppPalette.of(this);
}
