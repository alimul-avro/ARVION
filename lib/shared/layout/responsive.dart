import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// Layout breakpoints. Windows targets 1280x800 and above; Android phones start
/// around 360x800.
extension ResponsiveX on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  double get screenHeight => MediaQuery.sizeOf(this).height;

  bool get isDesktop => screenWidth >= AppSizes.desktopBreakpoint;

  bool get isTablet =>
      screenWidth >= AppSizes.tabletBreakpoint &&
      screenWidth < AppSizes.desktopBreakpoint;

  bool get isMobile => screenWidth < AppSizes.tabletBreakpoint;

  /// Tables switch to card lists below 900 logical pixels.
  bool get useCompactTables => screenWidth < 900;

  EdgeInsets get pagePadding => EdgeInsets.symmetric(
        horizontal: isMobile ? AppSpacing.lg : AppSpacing.xxl,
        vertical: isMobile ? AppSpacing.lg : AppSpacing.xl,
      );

  int get gridColumns {
    if (screenWidth >= 1400) return 4;
    if (screenWidth >= 1000) return 4;
    if (screenWidth >= 720) return 2;
    return 2;
  }
}

/// Simple responsive grid of equal-height cards.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.columns,
    this.spacing = AppSpacing.md,
    this.minItemWidth = 200,
  });

  final List<Widget> children;
  final int? columns;
  final double spacing;
  final double minItemWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int count = columns ??
            (constraints.maxWidth / minItemWidth)
                .floor()
                .clamp(1, 4)
                .toInt();
        final double width =
            (constraints.maxWidth - spacing * (count - 1)) / count;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (final Widget child in children)
              SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}
