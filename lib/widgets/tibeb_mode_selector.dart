import 'package:flutter/material.dart';
import '../core/theme/shiromeda_colors.dart';
import '../core/theme/shiromeda_palette.dart';
import 'tibeb_pattern.dart';

/// Traditional Ethiopian Tibeb-styled segmented Rent / Buy selector
/// with subtle diamond woven filigree, Deep Green & Ethiopian Gold accents,
/// and a matching heritage Explore All button.
class TibebModeBar extends StatelessWidget {
  const TibebModeBar({
    super.key,
    required this.isRentSelected,
    required this.onSelectRent,
    required this.onSelectBuy,
    required this.onExploreAll,
  });

  final bool isRentSelected;
  final VoidCallback onSelectRent;
  final VoidCallback onSelectBuy;
  final VoidCallback onExploreAll;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: palette.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: ShiromedaColors.ethiopianGold.withValues(alpha: 0.42),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: ShiromedaColors.deepGreen.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const TibebWovenStrip(height: 3.5),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        Expanded(
                          child: TibebOptionButton(
                            label: 'Rent',
                            icon: Icons.event_available_rounded,
                            selected: isRentSelected,
                            gradientColors: const [
                              ShiromedaColors.deepGreen,
                              ShiromedaColors.deepGreenLight,
                            ],
                            borderColor: ShiromedaColors.ethiopianGold,
                            patternColor: ShiromedaColors.ethiopianGold,
                            inactiveAccentColor: ShiromedaColors.deepGreen,
                            onTap: onSelectRent,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: TibebOptionButton(
                            label: 'Buy',
                            icon: Icons.shopping_bag_rounded,
                            selected: !isRentSelected,
                            gradientColors: const [
                              ShiromedaColors.ethiopianGold,
                              ShiromedaColors.ethiopianGoldDark,
                            ],
                            borderColor: ShiromedaColors.deepGreen,
                            patternColor: Colors.white,
                            inactiveAccentColor:
                                ShiromedaColors.ethiopianGoldDark,
                            onTap: onSelectBuy,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _TibebExploreButton(onTap: onExploreAll),
      ],
    );
  }
}

class TibebOptionButton extends StatelessWidget {
  const TibebOptionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.gradientColors,
    required this.borderColor,
    required this.patternColor,
    required this.inactiveAccentColor,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final List<Color> gradientColors;
  final Color borderColor;
  final Color patternColor;
  final Color inactiveAccentColor;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: compact ? 38 : 42,
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    colors: gradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: selected ? null : palette.inputBackground,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected
                  ? borderColor.withValues(alpha: 0.72)
                  : palette.border,
              width: selected ? 1.2 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: gradientColors.first.withValues(alpha: 0.24),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (selected)
                  Positioned.fill(
                    child: TibebPattern(
                      color: patternColor,
                      opacity: 0.22,
                      cellSize: 18,
                      vertical: false,
                    ),
                  ),
                Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: compact ? 15 : 16,
                          color: selected ? Colors.white : inactiveAccentColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: compact ? 13 : 13.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                            color: selected
                                ? Colors.white
                                : palette.primaryText,
                          ),
                        ),
                        if (selected) ...[
                          const SizedBox(width: 5),
                          Transform.rotate(
                            angle: 0.785398, // 45 deg diamond gem
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: patternColor,
                                borderRadius: BorderRadius.circular(1),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TibebExploreButton extends StatelessWidget {
  const _TibebExploreButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                ShiromedaColors.ethiopianGoldSoft,
                Color(0xFFFFFFFF),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: ShiromedaColors.ethiopianGold.withValues(alpha: 0.65),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: ShiromedaColors.ethiopianGold.withValues(alpha: 0.12),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.auto_awesome_mosaic_rounded,
                size: 16,
                color: palette.primaryGreen,
              ),
              const SizedBox(height: 2),
              Text(
                'Explore All',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: palette.primaryGreen,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
