import 'package:flutter/material.dart';
import 'shiromeda_colors.dart';

/// ThemeExtension exposing Shiromeda's semantic surfaces, borders, text,
/// and status tokens so widgets adapt cleanly to Light and Dark themes.
@immutable
class ShiromedaPalette extends ThemeExtension<ShiromedaPalette> {
  const ShiromedaPalette({
    required this.background,
    required this.secondaryBackground,
    required this.cardBackground,
    required this.inputBackground,
    required this.primaryGreen,
    required this.goldAccent,
    required this.primaryText,
    required this.secondaryText,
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

  final Color background;
  final Color secondaryBackground;
  final Color cardBackground;
  final Color inputBackground;
  final Color primaryGreen;
  final Color goldAccent;
  final Color primaryText;
  final Color secondaryText;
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

  static const light = ShiromedaPalette(
    background: ShiromedaColors.background,
    secondaryBackground: ShiromedaColors.secondaryBackground,
    cardBackground: ShiromedaColors.cardBackground,
    inputBackground: ShiromedaColors.inputBackground,
    primaryGreen: ShiromedaColors.deepGreen,
    goldAccent: ShiromedaColors.ethiopianGold,
    primaryText: ShiromedaColors.primaryText,
    secondaryText: ShiromedaColors.secondaryText,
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
    background: ShiromedaColors.darkBackground,
    secondaryBackground: ShiromedaColors.darkSecondaryBackground,
    cardBackground: ShiromedaColors.darkSurface,
    inputBackground: ShiromedaColors.darkSurfaceAlt,
    primaryGreen: ShiromedaColors.deepGreenLight,
    goldAccent: ShiromedaColors.ethiopianGold,
    primaryText: ShiromedaColors.darkPrimaryText,
    secondaryText: ShiromedaColors.darkSecondaryText,
    disabledText: ShiromedaColors.darkDisabledText,
    divider: ShiromedaColors.darkDivider,
    border: ShiromedaColors.darkBorder,
    success: Color(0xFF39A870),
    successSoft: Color(0xFF152C20),
    error: Color(0xFFE06666),
    errorSoft: Color(0xFF331B1B),
    warning: ShiromedaColors.ethiopianGold,
    warningSoft: Color(0xFF2D2514),
    info: Color(0xFF5A9BD8),
    infoSoft: Color(0xFF172738),
    greenSoft: Color(0xFF162C22),
  );

  @override
  ShiromedaPalette copyWith({
    Color? background,
    Color? secondaryBackground,
    Color? cardBackground,
    Color? inputBackground,
    Color? primaryGreen,
    Color? goldAccent,
    Color? primaryText,
    Color? secondaryText,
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
      background: background ?? this.background,
      secondaryBackground: secondaryBackground ?? this.secondaryBackground,
      cardBackground: cardBackground ?? this.cardBackground,
      inputBackground: inputBackground ?? this.inputBackground,
      primaryGreen: primaryGreen ?? this.primaryGreen,
      goldAccent: goldAccent ?? this.goldAccent,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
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
      background: Color.lerp(background, other.background, t)!,
      secondaryBackground: Color.lerp(secondaryBackground, other.secondaryBackground, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      inputBackground: Color.lerp(inputBackground, other.inputBackground, t)!,
      primaryGreen: Color.lerp(primaryGreen, other.primaryGreen, t)!,
      goldAccent: Color.lerp(goldAccent, other.goldAccent, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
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
