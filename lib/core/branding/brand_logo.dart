import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Approved brand artwork, extracted from the Stage 1 brand identity sheet.
///
/// The light-mode and dark-mode marks are distinct supplied variants, not a
/// recolour: the light mark is #007BFF, the dark-mode mark is #4DA6FF. The
/// widget below picks the variant from the *active* theme brightness, so
/// switching between light/dark/system swaps the logo without a restart.
abstract final class BrandAssets {
  static const String symbolLight = 'assets/branding/shared/symbol_light.png';
  static const String symbolDark = 'assets/branding/shared/symbol_dark.png';
  static const String appIcon = 'assets/icons/arvion_icon.png';
  static const String appIconDark = 'assets/icons/arvion_icon_dark.png';

  /// Aspect ratio of the extracted marks (width / height).
  static const double symbolAspect = 264 / 203;

  static String symbolFor(Brightness brightness) =>
      brightness == Brightness.dark ? symbolDark : symbolLight;

  static String appIconFor(Brightness brightness) =>
      brightness == Brightness.dark ? appIconDark : appIcon;
}

/// The ARVION symbol on its own (app bar, launcher tiles, document headers).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.height = 28});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      BrandAssets.symbolFor(Theme.of(context).brightness),
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'ARVION',
    );
  }
}

/// The approved lockup: supplied symbol + wordmark.
///
/// The wordmark is set in the bundled ArvionSans (bold) at the proportions of
/// the approved sheet; see docs/DESIGN_FIDELITY_REPORT.md for the one known
/// difference (the supplied sheet does not include a standalone vector
/// wordmark file).
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.height = 32,
    this.showWordmark = true,
    this.wordmarkColor,
  });

  final double height;
  final bool showWordmark;
  final Color? wordmarkColor;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final Color ink = wordmarkColor ??
        (palette.isDark ? Colors.white : const Color(0xFF22305A));

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        BrandMark(height: height),
        if (showWordmark) ...<Widget>[
          SizedBox(width: height * 0.34),
          Text(
            'ARVION',
            style: TextStyle(
              fontFamily: 'ArvionSans',
              fontSize: height * 0.74,
              fontWeight: FontWeight.w700,
              letterSpacing: height * 0.055,
              height: 1,
              color: ink,
            ),
          ),
        ],
      ],
    );
  }
}
