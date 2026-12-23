import 'package:flutter/material.dart';

/// Official Shiromeda brand palette and semantic Light/Dark tokens.
abstract final class ShiromedaColors {
  // Official Brand Identity
  static const Color deepGreen = Color(0xFF0E4B30);
  static const Color deepGreenDark = Color(0xFF093622);
  static const Color deepGreenLight = Color(0xFF1A6B46);
  static const Color deepGreenSoft = Color(0xFFEBF3EE);

  static const Color ethiopianGold = Color(0xFFD99B26);
  static const Color ethiopianGoldDark = Color(0xFFB8801A);
  static const Color ethiopianGoldSoft = Color(0xFFFDF6E7);

  // Light Theme System (Default)
  static const Color white = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFFFFFFF);
  static const Color secondaryBackground = Color(0xFFF7F9F7);
  static const Color surfaceAlt = Color(0xFFF7F9F7);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color inputBackground = Color(0xFFF7F9F7);

  static const Color primaryText = Color(0xFF202820);
  static const Color secondaryText = Color(0xFF6B756D);
  static const Color disabledText = Color(0xFFA6ACA7);
  static const Color mutedText = Color(0xFF87948A);

  static const Color border = Color(0xFFE5EAE5);
  static const Color divider = Color(0xFFEDF0ED);

  static const Color success = Color(0xFF237A4B);
  static const Color successSoft = Color(0xFFEAF5EF);
  static const Color error = Color(0xFFC62828);
  static const Color errorSoft = Color(0xFFFCEEEE);
  static const Color warning = Color(0xFFA96800);
  static const Color warningSoft = Color(0xFFFDF6E7);
  static const Color info = Color(0xFF3478B9);
  static const Color infoSoft = Color(0xFFEBF3FA);

  // Dark Theme System (Green-Neutral Palette)
  static const Color darkBackground = Color(0xFF101713);
  static const Color darkSecondaryBackground = Color(0xFF151E18);
  static const Color darkElevatedSurface = Color(0xFF1C2820);
  static const Color darkSurface = Color(0xFF202C24); // card background
  static const Color darkSurfaceAlt = Color(0xFF1A251E); // input background
  static const Color darkPrimaryBrand = Color(0xFF4D9B70);
  static const Color darkPrimaryAction = Color(0xFF246B45);
  static const Color darkGoldAccent = Color(0xFFE3B34F);
  static const Color darkPrimaryText = Color(0xFFF2F5F1);
  static const Color darkSecondaryText = Color(0xFFB2BDB4);
  static const Color darkMutedText = Color(0xFF87948A);
  static const Color darkDisabledText = Color(0xFF6B766F);
  static const Color darkBorder = Color(0xFF35443A);
  static const Color darkDivider = Color(0xFF2B382F);
  static const Color darkSuccess = Color(0xFF70C995);
  static const Color darkError = Color(0xFFFF7777);
  static const Color darkWarning = Color(0xFFF0BD62);
}
