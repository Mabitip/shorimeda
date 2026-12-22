import 'package:flutter/material.dart';
import '../core/theme/shiromeda_colors.dart';

enum ShiromedaLogoVariant {
  /// Deep Green (#0E4B30) & Ethiopian Gold (#D99B26) mark for light backgrounds.
  light,

  /// Ethiopian Gold (#D99B26) & White (#FFFFFF) mark for dark backgrounds.
  dark,
}

/// Official Shiromeda shopping bag emblem with optional wordmark.
/// Automatically switches to the Yellow & White dark variant when
/// [Theme.of(context).brightness] is [Brightness.dark] unless [variant] is explicitly set.
class ShiromedaLogo extends StatelessWidget {
  const ShiromedaLogo({
    super.key,
    this.size = 36,
    this.variant,
    this.showWordmark = true,
    this.wordmarkSize = 22,
    this.glow = false,
  });

  final double size;
  final ShiromedaLogoVariant? variant;
  final bool showWordmark;
  final double wordmarkSize;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final effectiveVariant = variant ??
        (Theme.of(context).brightness == Brightness.dark
            ? ShiromedaLogoVariant.dark
            : ShiromedaLogoVariant.light);

    final assetPath = effectiveVariant == ShiromedaLogoVariant.dark
        ? 'assets/images/shiromeda_mark_gold.png'
        : 'assets/images/shiromeda_mark.png';

    Widget mark = Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

    if (glow) {
      mark = Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: ShiromedaColors.ethiopianGold.withValues(alpha: 0.25),
              blurRadius: 28,
              spreadRadius: 4,
            ),
          ],
        ),
        child: mark,
      );
    }

    if (!showWordmark) return mark;

    final wordmarkColor = effectiveVariant == ShiromedaLogoVariant.dark
        ? ShiromedaColors.white
        : ShiromedaColors.deepGreen;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * 0.24),
        Text(
          'Shiromeda',
          style: TextStyle(
            fontSize: wordmarkSize,
            fontWeight: FontWeight.w800,
            color: wordmarkColor,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }
}
