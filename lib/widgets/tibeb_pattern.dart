import 'package:flutter/material.dart';
import '../core/theme/shiromeda_palette.dart';

/// Authentic Ethiopian geometric Tibeb diamond & cross-stitch pattern motif
/// used in headers, banners, and subtle cultural backgrounds.
class TibebPattern extends StatelessWidget {
  const TibebPattern({
    super.key,
    this.color = ShiromedaColors.ethiopianGold,
    this.secondaryColor,
    this.opacity = 0.22,
    this.cellSize = 26,
    this.vertical = true,
  });

  final Color color;
  final Color? secondaryColor;
  final double opacity;
  final double cellSize;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _TibebPainter(
            color: color.withValues(alpha: opacity),
            secondaryColor: (secondaryColor ?? color).withValues(
              alpha: (opacity * 0.72).clamp(0.0, 1.0),
            ),
            cellSize: cellSize,
            vertical: vertical,
          ),
        ),
      ),
    );
  }
}

class _TibebPainter extends CustomPainter {
  _TibebPainter({
    required this.color,
    required this.secondaryColor,
    required this.cellSize,
    required this.vertical,
  });

  final Color color;
  final Color secondaryColor;
  final double cellSize;
  final bool vertical;

  static final Map<String, _TibebGeometry> _geometryCache = {};

  _TibebGeometry _resolveGeometry(Size size) {
    final w = size.width.round();
    final h = size.height.round();
    final key = '$w|$h|${cellSize.toStringAsFixed(1)}';
    final existing = _geometryCache[key];
    if (existing != null) return existing;

    final cols = (size.width / cellSize).ceil().clamp(1, 24);
    final rows = (size.height / cellSize).ceil().clamp(1, 24);

    final outerPath = Path();
    final midPath = Path();
    final fillPath = Path();

    final half = cellSize * 0.36;
    final midHalf = half * 0.68;
    final innerHalf = half * 0.34;

    for (var r = 0; r < rows; r++) {
      final cy = r * cellSize + cellSize * 0.5;
      for (var c = 0; c < cols; c++) {
        final cx = c * cellSize + cellSize * 0.5;

        outerPath
          ..moveTo(cx, cy - half)
          ..lineTo(cx + half, cy)
          ..lineTo(cx, cy + half)
          ..lineTo(cx - half, cy)
          ..close();

        midPath
          ..moveTo(cx, cy - midHalf)
          ..lineTo(cx + midHalf, cy)
          ..lineTo(cx, cy + midHalf)
          ..lineTo(cx - midHalf, cy)
          ..close();

        fillPath
          ..moveTo(cx, cy - innerHalf)
          ..lineTo(cx + innerHalf, cy)
          ..lineTo(cx, cy + innerHalf)
          ..lineTo(cx - innerHalf, cy)
          ..close();

        if ((r + c).isEven) {
          fillPath
            ..moveTo(cx - half * 0.9, cy - half * 0.9)
            ..lineTo(cx - half * 0.55, cy - half * 0.9)
            ..lineTo(cx - half * 0.9, cy - half * 0.55)
            ..close();
        }
      }
    }

    if (_geometryCache.length > 16) {
      _geometryCache.clear();
    }
    final built = _TibebGeometry(
      outerPath: outerPath,
      midPath: midPath,
      fillPath: fillPath,
    );
    _geometryCache[key] = built;
    return built;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final accentStroke = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final fillPaint = Paint()
      ..color = color.withValues(alpha: (color.a * 0.55).clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;

    // Subtle woven guide rails along the edge
    if (vertical) {
      canvas.drawLine(const Offset(3, 0), Offset(3, size.height), strokePaint);
      canvas.drawLine(
        Offset(size.width - 3, 0),
        Offset(size.width - 3, size.height),
        strokePaint,
      );
    } else {
      canvas.drawLine(const Offset(0, 3), Offset(size.width, 3), strokePaint);
      canvas.drawLine(
        Offset(0, size.height - 3),
        Offset(size.width, size.height - 3),
        strokePaint,
      );
    }

    final geom = _resolveGeometry(size);
    canvas.drawPath(geom.outerPath, strokePaint);
    canvas.drawPath(geom.midPath, accentStroke);
    canvas.drawPath(geom.fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _TibebPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.cellSize != cellSize ||
      oldDelegate.vertical != vertical;
}

class _TibebGeometry {
  const _TibebGeometry({
    required this.outerPath,
    required this.midPath,
    required this.fillPath,
  });

  final Path outerPath;
  final Path midPath;
  final Path fillPath;
}

/// Thin horizontal Habesha Tibeb divider accent for section headers.
class TibebAccentBar extends StatelessWidget {
  const TibebAccentBar({super.key, this.width = 48});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: width * 0.55,
          height: 3,
          decoration: BoxDecoration(
            color: ShiromedaColors.deepGreen,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Transform.rotate(
          angle: 0.785398,
          child: Container(
            width: 5,
            height: 5,
            color: ShiromedaColors.ethiopianGold,
          ),
        ),
        const SizedBox(width: 4),
        Container(
          width: width * 0.35,
          height: 3,
          decoration: BoxDecoration(
            color: ShiromedaColors.ethiopianGold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}

/// Full-width Ethiopian woven Tibeb border strip (Deep Green + Ethiopian Gold).
/// Ideal for framing app bars, cultural banners, and bottom navigation rails.
class TibebWovenStrip extends StatelessWidget {
  const TibebWovenStrip({
    super.key,
    this.height = 10,
    this.dark = false,
  });

  final double height;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _TibebStripPainter(dark: dark),
        ),
      ),
    );
  }
}

class _TibebStripPainter extends CustomPainter {
  const _TibebStripPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = dark ? ShiromedaColors.deepGreenDark : ShiromedaColors.deepGreen;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final goldPaint = Paint()..color = ShiromedaColors.ethiopianGold;
    final creamPaint = Paint()..color = const Color(0xFFFDFBF6);

    final step = (size.height * 1.35).clamp(6.0, 20.0);
    final count = (size.width / step).ceil() + 1;
    final cy = size.height * 0.5;
    final r = size.height * 0.36;

    for (var i = 0; i < count; i++) {
      final cx = i * step + step * 0.5;
      final outer = Path()
        ..moveTo(cx, cy - r)
        ..lineTo(cx + r, cy)
        ..lineTo(cx, cy + r)
        ..lineTo(cx - r, cy)
        ..close();
      canvas.drawPath(outer, i.isEven ? goldPaint : creamPaint);

      final innerR = r * 0.42;
      final inner = Path()
        ..moveTo(cx, cy - innerR)
        ..lineTo(cx + innerR, cy)
        ..lineTo(cx, cy + innerR)
        ..lineTo(cx - innerR, cy)
        ..close();
      canvas.drawPath(inner, bgPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TibebStripPainter oldDelegate) =>
      oldDelegate.dark != dark;
}

/// Refined Ethiopian shemma-cream & subtle woven Tibeb background surface
/// that preserves bright light-theme readability while giving screens
/// an authentic cultural texture.
class TibebCulturalBackground extends StatelessWidget {
  const TibebCulturalBackground({
    super.key,
    required this.child,
    this.patternOpacity = 0.045,
  });

  final Widget child;
  final double patternOpacity;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Subtle warm Ethiopian cotton/shemma wash in light mode
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? [palette.background, palette.secondaryBackground]
                  : const [
                      Color(0xFFFDFBF6),
                      Color(0xFFF7F9F6),
                      Color(0xFFFFFFFF),
                    ],
            ),
          ),
        ),
        // Subtle large-scale woven Tibeb diamond lattice watermark
        Positioned.fill(
          child: TibebPattern(
            color: isDark ? ShiromedaColors.ethiopianGold : ShiromedaColors.deepGreen,
            secondaryColor: ShiromedaColors.ethiopianGold,
            opacity: patternOpacity,
            cellSize: 44,
            vertical: false,
          ),
        ),
        child,
      ],
    );
  }
}
