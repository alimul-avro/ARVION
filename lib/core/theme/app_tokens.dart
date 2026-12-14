import 'package:flutter/material.dart';

import 'app_palette.dart';

/// Spacing scale used by every screen.
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
}

/// Corner radii from the approved component library.
abstract final class AppRadii {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 10;
  static const double lg = 14;
  static const double xl = 18;
  static const double pill = 999;
}

abstract final class AppSizes {
  static const double sidebarExpanded = 232;
  static const double sidebarCollapsed = 76;
  static const double topBarHeight = 68;
  static const double mobileBarHeight = 56;
  static const double controlHeight = 42;
  static const double tableRowHeight = 52;

  /// Desktop layout reference: 1280 x 800 logical and above.
  static const double desktopBreakpoint = 1000;

  /// Tablet / small-window layout.
  static const double tabletBreakpoint = 720;
}

/// Typography: the approved sheets use a neutral grotesque for English and
/// Noto Sans Bengali for Bangla. Both are bundled (assets/fonts).
abstract final class AppTextStyles {
  static const String fontFamily = 'ArvionSans';
  static const List<String> fontFallback = <String>['ArvionBengali'];

  static TextTheme textTheme(AppPalette p) {
    TextStyle base(double size, FontWeight weight, {double? height, Color? color, double spacing = 0}) {
      return TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallback,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: spacing,
        color: color ?? p.textPrimary,
      );
    }

    return TextTheme(
      displaySmall: base(30, FontWeight.w700, height: 1.15, spacing: -0.6),
      headlineLarge: base(26, FontWeight.w700, height: 1.2, spacing: -0.5),
      headlineMedium: base(22, FontWeight.w700, height: 1.25, spacing: -0.4),
      headlineSmall: base(19, FontWeight.w600, height: 1.3, spacing: -0.3),
      titleLarge: base(16.5, FontWeight.w600, height: 1.3, spacing: -0.2),
      titleMedium: base(15, FontWeight.w600, height: 1.35),
      titleSmall: base(13.5, FontWeight.w600, height: 1.35),
      bodyLarge: base(14.5, FontWeight.w400, height: 1.45, color: p.textPrimary),
      bodyMedium: base(13.5, FontWeight.w400, height: 1.45, color: p.textPrimary),
      bodySmall: base(12, FontWeight.w400, height: 1.4, color: p.textSecondary),
      labelLarge: base(13.5, FontWeight.w600, height: 1.2),
      labelMedium: base(12, FontWeight.w600, height: 1.2, color: p.textSecondary),
      labelSmall: base(11, FontWeight.w600, height: 1.2, spacing: 0.2, color: p.textSecondary),
    );
  }
}
