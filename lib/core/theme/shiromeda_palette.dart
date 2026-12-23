import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'shiromeda_colors.dart';
export 'shiromeda_colors.dart';

/// ThemeExtension exposing Shiromeda's semantic surfaces, borders, text,
/// action, and status tokens so widgets adapt cleanly to Light and Dark themes.
@immutable
class ShiromedaPalette extends ThemeExtension<ShiromedaPalette> {
  const ShiromedaPalette({
    required this.isDark,
    required this.background,
    required this.secondaryBackground,
    required this.elevatedSurface,
    required this.cardBackground,
    required this.inputBackground,
    required this.primaryGreen,
    required this.primaryAction,
    required this.goldAccent,
    required this.primaryText,
    required this.secondaryText,
    required this.mutedText,
    required this.disabledText,
    required this.divider,
    required this.border,
    required this.success,
    required this.successSoft,
    required this.error,
    required this.errorSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.greenSoft,
  });

  final bool isDark;
  final Color background;
  final Color secondaryBackground;
  final Color elevatedSurface;
  final Color cardBackground;
  final Color inputBackground;
  final Color primaryGreen;
  final Color primaryAction;
  final Color goldAccent;
  final Color primaryText;
  final Color secondaryText;
  final Color mutedText;
  final Color disabledText;
  final Color divider;
  final Color border;
  final Color success;
  final Color successSoft;
  final Color error;
  final Color errorSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;
  final Color greenSoft;

  SystemUiOverlayStyle get systemOverlayStyle => SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: isDark ? elevatedSurface : background,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarDividerColor: divider,
      );

  static const light = ShiromedaPalette(
    isDark: false,
    background: ShiromedaColors.background,
    secondaryBackground: ShiromedaColors.secondaryBackground,
    elevatedSurface: ShiromedaColors.white,
    cardBackground: ShiromedaColors.cardBackground,
    inputBackground: ShiromedaColors.inputBackground,
    primaryGreen: ShiromedaColors.deepGreen,
    primaryAction: ShiromedaColors.deepGreen,
    goldAccent: ShiromedaColors.ethiopianGold,
    primaryText: ShiromedaColors.primaryText,
    secondaryText: ShiromedaColors.secondaryText,
    mutedText: ShiromedaColors.mutedText,
    disabledText: ShiromedaColors.disabledText,
    divider: ShiromedaColors.divider,
    border: ShiromedaColors.border,
    success: ShiromedaColors.success,
    successSoft: ShiromedaColors.successSoft,
    error: ShiromedaColors.error,
    errorSoft: ShiromedaColors.errorSoft,
    warning: ShiromedaColors.warning,
    warningSoft: ShiromedaColors.warningSoft,
    info: ShiromedaColors.info,
    infoSoft: ShiromedaColors.infoSoft,
    greenSoft: ShiromedaColors.deepGreenSoft,
  );

  static const dark = ShiromedaPalette(
    isDark: true,
    background: ShiromedaColors.darkBackground,
    secondaryBackground: ShiromedaColors.darkSecondaryBackground,
    elevatedSurface: ShiromedaColors.darkElevatedSurface,
    cardBackground: ShiromedaColors.darkSurface,
    inputBackground: ShiromedaColors.darkSurfaceAlt,
    primaryGreen: ShiromedaColors.darkPrimaryBrand,
    primaryAction: ShiromedaColors.darkPrimaryAction,
    goldAccent: ShiromedaColors.darkGoldAccent,
    primaryText: ShiromedaColors.darkPrimaryText,
    secondaryText: ShiromedaColors.darkSecondaryText,
    mutedText: ShiromedaColors.darkMutedText,
    disabledText: ShiromedaColors.darkDisabledText,
    divider: ShiromedaColors.darkDivider,
    border: ShiromedaColors.darkBorder,
    success: ShiromedaColors.darkSuccess,
    successSoft: Color(0xFF1A3A28),
    error: ShiromedaColors.darkError,
    errorSoft: Color(0xFF3E1E21),
    warning: ShiromedaColors.darkWarning,
    warningSoft: Color(0xFF3B2E16),
    info: Color(0xFF79BCF4),
    infoSoft: Color(0xFF1B344D),
    greenSoft: Color(0xFF1B3827),
  );

  @override
  ShiromedaPalette copyWith({
    bool? isDark,
    Color? background,
    Color? secondaryBackground,
    Color? elevatedSurface,
    Color? cardBackground,
    Color? inputBackground,
    Color? primaryGreen,
    Color? primaryAction,
    Color? goldAccent,
    Color? primaryText,
    Color? secondaryText,
    Color? mutedText,
    Color? disabledText,
    Color? divider,
    Color? border,
    Color? success,
    Color? successSoft,
    Color? error,
    Color? errorSoft,
    Color? warning,
    Color? warningSoft,
    Color? info,
    Color? infoSoft,
    Color? greenSoft,
  }) {
    return ShiromedaPalette(
      isDark: isDark ?? this.isDark,
      background: background ?? this.background,
      secondaryBackground: secondaryBackground ?? this.secondaryBackground,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      cardBackground: cardBackground ?? this.cardBackground,
      inputBackground: inputBackground ?? this.inputBackground,
      primaryGreen: primaryGreen ?? this.primaryGreen,
      primaryAction: primaryAction ?? this.primaryAction,
      goldAccent: goldAccent ?? this.goldAccent,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      mutedText: mutedText ?? this.mutedText,
      disabledText: disabledText ?? this.disabledText,
      divider: divider ?? this.divider,
      border: border ?? this.border,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      error: error ?? this.error,
      errorSoft: errorSoft ?? this.errorSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      greenSoft: greenSoft ?? this.greenSoft,
    );
  }

  @override
  ShiromedaPalette lerp(covariant ThemeExtension<ShiromedaPalette>? other, double t) {
    if (other is! ShiromedaPalette) return this;
    return ShiromedaPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: Color.lerp(background, other.background, t)!,
      secondaryBackground: Color.lerp(secondaryBackground, other.secondaryBackground, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      inputBackground: Color.lerp(inputBackground, other.inputBackground, t)!,
      primaryGreen: Color.lerp(primaryGreen, other.primaryGreen, t)!,
      primaryAction: Color.lerp(primaryAction, other.primaryAction, t)!,
      goldAccent: Color.lerp(goldAccent, other.goldAccent, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      disabledText: Color.lerp(disabledText, other.disabledText, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      border: Color.lerp(border, other.border, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorSoft: Color.lerp(errorSoft, other.errorSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      greenSoft: Color.lerp(greenSoft, other.greenSoft, t)!,
    );
  }
}

extension ShiromedaThemeContext on BuildContext {
  ShiromedaPalette get palette =>
      Theme.of(this).extension<ShiromedaPalette>() ?? ShiromedaPalette.light;
}
