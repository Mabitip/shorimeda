import 'package:flutter/material.dart';

/// Official Shiromeda brand palette and light-first semantic tokens.
abstract final class ShiromedaColors {
  // Primary Brand Colors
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
  static const Color secondaryBackground = Color(0xFFF8F9F7);
  static const Color surfaceAlt = Color(0xFFF7F8F6);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color inputBackground = Color(0xFFF7F8F6);

  static const Color primaryText = Color(0xFF202820);
  static const Color secondaryText = Color(0xFF737B75);
  static const Color disabledText = Color(0xFFA6ACA7);
  static const Color mutedText = Color(0xFFA6ACA7);

  static const Color divider = Color(0xFFE9ECE9);
  static const Color border = Color(0xFFE5E9E5);

  static const Color success = Color(0xFF218653);
  static const Color successSoft = Color(0xFFEAF5EF);
  static const Color error = Color(0xFFD64545);
  static const Color errorSoft = Color(0xFFFCEEEE);
  static const Color warning = Color(0xFFD99B26);
  static const Color warningSoft = Color(0xFFFDF6E7);
  static const Color info = Color(0xFF3478B9);
  static const Color infoSoft = Color(0xFFEBF3FA);

  // Optional Dark Mode Tokens
  static const Color darkBackground = Color(0xFF0E1512);
  static const Color darkSecondaryBackground = Color(0xFF141E1A);
  static const Color darkSurface = Color(0xFF18241F);
  static const Color darkSurfaceAlt = Color(0xFF1F2D27);
  static const Color darkBorder = Color(0xFF2A3A33);
  static const Color darkDivider = Color(0xFF24332C);
  static const Color darkPrimaryText = Color(0xFFF1F4F2);
  static const Color darkSecondaryText = Color(0xFFA5B0A8);
  static const Color darkDisabledText = Color(0xFF6B766F);
}
