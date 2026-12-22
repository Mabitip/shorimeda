import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'shiromeda_colors.dart';
import 'shiromeda_palette.dart';

/// Centralized Material 3 design system for Shiromeda.
/// Light (White #FFFFFF) is the default theme; Dark mode is user-selectable.
abstract final class ShiromedaTheme {
  static const List<String> _fontFallback = [
    'Inter',
    'Noto Sans Ethiopic',
    'Roboto',
    'sans-serif',
  ];

  static TextTheme _buildTextTheme({
    required Color primaryText,
    required Color secondaryText,
  }) {
    return TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        color: primaryText,
        letterSpacing: -0.5,
        height: 1.25,
        fontFamilyFallback: _fontFallback,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: primaryText,
        letterSpacing: -0.4,
        height: 1.28,
        fontFamilyFallback: _fontFallback,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: primaryText,
        letterSpacing: -0.25,
        height: 1.3,
        fontFamilyFallback: _fontFallback,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: primaryText,
        letterSpacing: -0.2,
        height: 1.32,
        fontFamilyFallback: _fontFallback,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: primaryText,
        height: 1.35,
        fontFamilyFallback: _fontFallback,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: primaryText,
        height: 1.35,
        fontFamilyFallback: _fontFallback,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: primaryText,
        height: 1.48,
        fontFamilyFallback: _fontFallback,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: primaryText,
        height: 1.45,
        fontFamilyFallback: _fontFallback,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: secondaryText,
        height: 1.4,
        fontFamilyFallback: _fontFallback,
      ),
      labelLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: primaryText,
        fontFamilyFallback: _fontFallback,
      ),
      labelMedium: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: secondaryText,
        fontFamilyFallback: _fontFallback,
      ),
    );
  }

  static ThemeData get light {
    const p = ShiromedaPalette.light;
    final colorScheme = const ColorScheme.light(
      primary: ShiromedaColors.deepGreen,
      onPrimary: ShiromedaColors.white,
      secondary: ShiromedaColors.ethiopianGold,
      onSecondary: ShiromedaColors.white,
      surface: ShiromedaColors.white,
      onSurface: ShiromedaColors.primaryText,
      surfaceContainerLowest: ShiromedaColors.white,
      surfaceContainerLow: ShiromedaColors.secondaryBackground,
      surfaceContainer: ShiromedaColors.inputBackground,
      error: ShiromedaColors.error,
      onError: ShiromedaColors.white,
      outline: ShiromedaColors.border,
      outlineVariant: ShiromedaColors.divider,
    );

    final textTheme = _buildTextTheme(
      primaryText: p.primaryText,
      secondaryText: p.secondaryText,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      fontFamilyFallback: _fontFallback,
      extensions: const [p],
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.primaryText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 58,
        shape: Border(bottom: BorderSide(color: p.divider, width: 1)),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
        ),
        iconTheme: IconThemeData(color: p.primaryText, size: 22),
        titleTextStyle: TextStyle(
          color: p.primaryText,
          fontSize: 19,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.25,
          fontFamilyFallback: _fontFallback,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.cardBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ShiromedaColors.deepGreen,
          foregroundColor: ShiromedaColors.white,
          disabledBackgroundColor: ShiromedaColors.divider,
          disabledForegroundColor: ShiromedaColors.disabledText,
          elevation: 0,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
            fontFamilyFallback: _fontFallback,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: ShiromedaColors.white,
          foregroundColor: ShiromedaColors.deepGreen,
          disabledForegroundColor: ShiromedaColors.disabledText,
          side: const BorderSide(color: ShiromedaColors.deepGreen, width: 1.2),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: _fontFallback,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ShiromedaColors.deepGreen,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: _fontFallback,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: ShiromedaColors.deepGreen,
        foregroundColor: ShiromedaColors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.inputBackground,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(
          color: p.secondaryText,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: TextStyle(
          color: p.secondaryText,
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ShiromedaColors.deepGreen, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.error, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.background,
        selectedColor: ShiromedaColors.deepGreen,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: p.primaryText,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ShiromedaColors.white,
        ),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: p.background,
        selectedItemColor: ShiromedaColors.deepGreen,
        unselectedItemColor: p.secondaryText,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.greenSoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? ShiromedaColors.deepGreen : p.secondaryText,
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.primaryText,
        contentTextStyle: const TextStyle(color: ShiromedaColors.white, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: p.divider,
        thickness: 1,
        space: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? ShiromedaColors.white : p.secondaryText,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? ShiromedaColors.deepGreen
              : p.divider,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? ShiromedaColors.deepGreen
              : Colors.transparent,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? ShiromedaColors.deepGreen
              : p.secondaryText,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: ShiromedaColors.deepGreen,
        linearTrackColor: p.divider,
      ),
    );
  }

  static ThemeData get dark {
    const p = ShiromedaPalette.dark;
    final colorScheme = ColorScheme.dark(
      primary: ShiromedaColors.deepGreenLight,
      onPrimary: ShiromedaColors.white,
      secondary: ShiromedaColors.ethiopianGold,
      onSecondary: ShiromedaColors.deepGreenDark,
      surface: p.cardBackground,
      onSurface: p.primaryText,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.secondaryBackground,
      surfaceContainer: p.inputBackground,
      error: p.error,
      onError: ShiromedaColors.white,
      outline: p.border,
      outlineVariant: p.divider,
    );

    final textTheme = _buildTextTheme(
      primaryText: p.primaryText,
      secondaryText: p.secondaryText,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      fontFamilyFallback: _fontFallback,
      extensions: const [p],
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.primaryText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 58,
        shape: Border(bottom: BorderSide(color: p.divider, width: 1)),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
        iconTheme: IconThemeData(color: p.primaryText, size: 22),
        titleTextStyle: TextStyle(
          color: p.primaryText,
          fontSize: 19,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.25,
          fontFamilyFallback: _fontFallback,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.cardBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ShiromedaColors.deepGreen,
          foregroundColor: ShiromedaColors.white,
          disabledBackgroundColor: p.border,
          disabledForegroundColor: p.disabledText,
          elevation: 0,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
            fontFamilyFallback: _fontFallback,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: p.cardBackground,
          foregroundColor: ShiromedaColors.ethiopianGold,
          disabledForegroundColor: p.disabledText,
          side: const BorderSide(color: ShiromedaColors.ethiopianGold, width: 1.2),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: _fontFallback,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ShiromedaColors.ethiopianGold,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: _fontFallback,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: ShiromedaColors.deepGreen,
        foregroundColor: ShiromedaColors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.inputBackground,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(color: p.secondaryText, fontSize: 14),
        labelStyle: TextStyle(color: p.secondaryText, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ShiromedaColors.ethiopianGold, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.error, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.cardBackground,
        selectedColor: ShiromedaColors.deepGreen,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: p.primaryText,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ShiromedaColors.white,
        ),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: p.cardBackground,
        selectedItemColor: ShiromedaColors.ethiopianGold,
        unselectedItemColor: p.secondaryText,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.cardBackground,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.greenSoft,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.cardBackground,
        contentTextStyle: TextStyle(color: p.primaryText, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: p.divider,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: ShiromedaColors.ethiopianGold,
        linearTrackColor: p.divider,
      ),
    );
  }
}
