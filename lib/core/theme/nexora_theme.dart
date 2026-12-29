import 'package:flutter/material.dart';

import 'nexora_colors.dart';

/// Material 3 dark theme matching docs/DESIGN.md and restrained dark craft.
abstract final class NexoraTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: NexoraColors.primary,
      onPrimary: Colors.white,
      secondary: NexoraColors.secondary,
      onSecondary: Colors.white,
      tertiary: NexoraColors.accent,
      surface: NexoraColors.bgSurface,
      onSurface: NexoraColors.textPrimary,
      error: NexoraColors.error,
      onError: Colors.white,
      outline: NexoraColors.borderSubtle,
    );

    const textTheme = TextTheme(
      displayLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.18,
        letterSpacing: -0.6,
        color: NexoraColors.textPrimary,
      ),
      displayMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: -0.5,
        color: NexoraColors.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.22,
        letterSpacing: -0.35,
        color: NexoraColors.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.22,
        letterSpacing: -0.3,
        color: NexoraColors.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: -0.15,
        color: NexoraColors.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: 0.05,
        color: NexoraColors.textSecondary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        letterSpacing: -0.05,
        color: NexoraColors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        letterSpacing: -0.05,
        color: NexoraColors.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: NexoraColors.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.25,
        letterSpacing: -0.05,
        color: NexoraColors.textPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.3,
        letterSpacing: 0.05,
        color: NexoraColors.textSecondary,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.25,
        letterSpacing: 0.15,
        color: NexoraColors.textMuted,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: NexoraColors.bgCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: NexoraColors.bgCanvas,
        foregroundColor: NexoraColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          height: 1.22,
          letterSpacing: -0.3,
          color: NexoraColors.textPrimary,
        ),
      ),
      cardTheme: CardTheme(
        color: NexoraColors.bgSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: NexoraColors.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NexoraColors.bgSurfaceElevated,
        hintStyle: const TextStyle(
          color: NexoraColors.textMuted,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NexoraColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NexoraColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NexoraColors.borderFocus),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NexoraColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NexoraColors.error),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: NexoraColors.bgSurfaceElevated,
        selectedColor: NexoraColors.primary.withOpacity(0.16),
        disabledColor: NexoraColors.bgSurface,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        labelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: NexoraColors.textSecondary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: NexoraColors.primaryHover,
        ),
        checkmarkColor: NexoraColors.primaryHover,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: NexoraColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: NexoraColors.bgSurfaceElevated,
          disabledForegroundColor: NexoraColors.textMuted,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: NexoraColors.textPrimary,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: NexoraColors.borderSubtle),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.05,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: NexoraColors.primaryHover,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.05,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: NexoraColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: NexoraColors.bgSurfaceElevated,
        contentTextStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: NexoraColors.textPrimary,
        ),
        actionTextColor: NexoraColors.primaryHover,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: NexoraColors.borderSubtle),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: NexoraColors.bgSurface,
        indicatorColor: NexoraColors.primary.withOpacity(0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            letterSpacing: 0.1,
            color: isSelected
                ? NexoraColors.primaryHover
                : NexoraColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: isSelected
                ? NexoraColors.primaryHover
                : NexoraColors.textSecondary,
          );
        }),
      ),
    );
  }
}
