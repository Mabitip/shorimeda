import 'package:flutter/material.dart';
import '../core/theme/shiromeda_palette.dart';
import 'tibeb_pattern.dart';

/// Sleek Shiromeda Rent / Buy segmented pill selector paired with a matching
/// Ethiopian Gold & Green Explore All action button.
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
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: palette.isDark
                  ? palette.elevatedSurface
                  : const Color(0xFFF3F0E8),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: palette.isDark
                    ? palette.border
                    : ShiromedaColors.ethiopianGold.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TibebOptionButton(
                    label: 'Rent',
                    icon: Icons.access_time_rounded,
                    selected: isRentSelected,
                    gradientColors: palette.isDark
                        ? [palette.primaryAction, palette.primaryGreen]
                        : const [
                            ShiromedaColors.deepGreen,
                            ShiromedaColors.deepGreenLight,
                          ],
                    borderColor: ShiromedaColors.ethiopianGold,
                    patternColor: ShiromedaColors.ethiopianGold,
                    inactiveAccentColor: palette.primaryText,
                    onTap: onSelectRent,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: TibebOptionButton(
                    label: 'Buy',
                    icon: Icons.shopping_bag_outlined,
                    selected: !isRentSelected,
                    gradientColors: const [
                      ShiromedaColors.ethiopianGold,
                      ShiromedaColors.ethiopianGoldDark,
                    ],
                    borderColor: ShiromedaColors.deepGreen,
                    patternColor: Colors.white,
                    inactiveAccentColor: palette.primaryText,
                    onTap: onSelectBuy,
                  ),
                ),
              ],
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
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: compact ? 36 : 40,
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    colors: gradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: selected ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected && !palette.isDark
                ? [
                    BoxShadow(
                      color: gradientColors.first.withValues(alpha: 0.2),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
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
                      opacity: 0.14,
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
                            letterSpacing: 0.15,
                            color: selected ? Colors.white : palette.primaryText,
                          ),
                        ),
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
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: palette.isDark
                ? palette.elevatedSurface
                : const Color(0xFFFAF4E6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: palette.goldAccent.withValues(alpha: 0.55),
              width: 1.1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.grid_view_rounded,
                size: 16,
                color: palette.isDark
                    ? palette.goldAccent
                    : ShiromedaColors.ethiopianGoldDark,
              ),
              const SizedBox(height: 2),
              Text(
                'Explore All',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: palette.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
