import 'package:flutter/material.dart';
import 'shiromeda_palette.dart';

/// Centralized Material 3 design system for Shiromeda.
/// Light (White #FFFFFF) is the default theme; Dark uses a balanced dark green-neutral surface hierarchy.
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

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ShiromedaPalette p,
    required ColorScheme colorScheme,
    required Color onActionColor,
    required Color chipSelectedBg,
    required Color chipSelectedFg,
    required Color focusBorderColor,
  }) {
    final isDark = brightness == Brightness.dark;
    final textTheme = _buildTextTheme(
      primaryText: p.primaryText,
      secondaryText: p.secondaryText,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.cardBackground,
      cardColor: p.cardBackground,
      dividerColor: p.divider,
      fontFamilyFallback: _fontFallback,
      extensions: [p],
      textTheme: textTheme,
      iconTheme: IconThemeData(color: p.primaryText, size: 22),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.primaryText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 58,
        shape: Border(bottom: BorderSide(color: p.divider, width: 1)),
        systemOverlayStyle: p.systemOverlayStyle,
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
      listTileTheme: ListTileThemeData(
        iconColor: p.primaryGreen,
        textColor: p.primaryText,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primaryAction,
          foregroundColor: onActionColor,
          disabledBackgroundColor: p.divider,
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
          backgroundColor: isDark ? p.elevatedSurface : p.cardBackground,
          foregroundColor: isDark ? p.primaryText : p.primaryGreen,
          disabledForegroundColor: p.disabledText,
          side: BorderSide(
            color: isDark ? p.primaryGreen : p.primaryGreen,
            width: 1.2,
          ),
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
          foregroundColor: p.primaryGreen,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFamilyFallback: _fontFallback,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.goldAccent,
        foregroundColor: ShiromedaColors.deepGreenDark,
        elevation: isDark ? 1 : 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.inputBackground,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(
          color: p.mutedText,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          fontFamilyFallback: _fontFallback,
        ),
        labelStyle: TextStyle(
          color: p.secondaryText,
          fontSize: 14,
          fontFamilyFallback: _fontFallback,
        ),
        prefixIconColor: p.secondaryText,
        suffixIconColor: p.secondaryText,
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
          borderSide: BorderSide(color: focusBorderColor, width: 1.5),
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
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.elevatedSurface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStatePropertyAll(BorderSide(color: p.border)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.elevatedSurface,
        surfaceTintColor: Colors.transparent,
        textStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.cardBackground,
        selectedColor: chipSelectedBg,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: p.primaryText,
          fontFamilyFallback: _fontFallback,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: chipSelectedFg,
          fontFamilyFallback: _fontFallback,
        ),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: isDark ? p.elevatedSurface : p.background,
        selectedItemColor: isDark ? p.primaryText : p.primaryGreen,
        unselectedItemColor: p.mutedText,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? p.elevatedSurface : p.background,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.greenSoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? (isDark ? p.primaryText : p.primaryGreen)
                : p.secondaryText,
          );
        }),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: isDark ? p.primaryText : p.primaryGreen,
        unselectedLabelColor: p.secondaryText,
        indicatorColor: isDark ? p.goldAccent : p.primaryGreen,
        dividerColor: p.divider,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? p.elevatedSurface : p.cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? p.elevatedSurface : p.cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? p.elevatedSurface : p.primaryText,
        contentTextStyle: TextStyle(
          color: isDark ? p.primaryText : ShiromedaColors.white,
          fontSize: 13.5,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: isDark ? BorderSide(color: p.border) : BorderSide.none,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.divider,
        thickness: 1,
        space: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (isDark ? ShiromedaColors.deepGreenDark : ShiromedaColors.white)
              : p.secondaryText,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (isDark ? p.primaryGreen : p.primaryAction)
              : p.divider,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (isDark ? p.primaryGreen : p.primaryAction)
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(
          isDark ? p.background : ShiromedaColors.white,
        ),
        side: BorderSide(color: p.border, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? p.primaryGreen
              : p.secondaryText,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primaryGreen,
        linearTrackColor: p.divider,
      ),
    );
  }

  static ThemeData get light => _buildTheme(
        brightness: Brightness.light,
        p: ShiromedaPalette.light,
        colorScheme: const ColorScheme.light(
          primary: ShiromedaColors.deepGreen,
          onPrimary: ShiromedaColors.white,
          secondary: ShiromedaColors.ethiopianGold,
          onSecondary: ShiromedaColors.deepGreenDark,
          surface: ShiromedaColors.cardBackground,
          onSurface: ShiromedaColors.primaryText,
          surfaceContainerLowest: ShiromedaColors.background,
          surfaceContainerLow: ShiromedaColors.secondaryBackground,
          surfaceContainer: ShiromedaColors.inputBackground,
          error: ShiromedaColors.error,
          onError: ShiromedaColors.white,
          outline: ShiromedaColors.border,
          outlineVariant: ShiromedaColors.divider,
        ),
        onActionColor: ShiromedaColors.white,
        chipSelectedBg: ShiromedaColors.deepGreen,
        chipSelectedFg: ShiromedaColors.white,
        focusBorderColor: ShiromedaColors.deepGreen,
      );

  static ThemeData get dark => _buildTheme(
        brightness: Brightness.dark,
        p: ShiromedaPalette.dark,
        colorScheme: const ColorScheme.dark(
          primary: ShiromedaColors.darkPrimaryBrand,
          onPrimary: ShiromedaColors.darkPrimaryText,
          secondary: ShiromedaColors.darkGoldAccent,
          onSecondary: ShiromedaColors.deepGreenDark,
          surface: ShiromedaColors.darkSurface,
          onSurface: ShiromedaColors.darkPrimaryText,
          surfaceContainerLowest: ShiromedaColors.darkBackground,
          surfaceContainerLow: ShiromedaColors.darkSecondaryBackground,
          surfaceContainerHighest: ShiromedaColors.darkElevatedSurface,
          surfaceContainer: ShiromedaColors.darkSurfaceAlt,
          error: ShiromedaColors.darkError,
          onError: ShiromedaColors.darkBackground,
          outline: ShiromedaColors.darkBorder,
          outlineVariant: ShiromedaColors.darkDivider,
        ),
        onActionColor: ShiromedaColors.darkPrimaryText,
        chipSelectedBg: ShiromedaColors.darkPrimaryAction,
        chipSelectedFg: ShiromedaColors.darkPrimaryText,
        focusBorderColor: ShiromedaColors.darkPrimaryBrand,
      );
}
