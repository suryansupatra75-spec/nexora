import 'package:flutter/material.dart';

import 'nexora_colors.dart';

/// Material 3 dark theme matching docs/DESIGN.md (16dp cards, 12dp inputs, 48dp targets).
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

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: NexoraColors.bgCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: NexoraColors.bgCanvas,
        foregroundColor: NexoraColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: NexoraColors.bgSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: NexoraColors.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NexoraColors.bgSurfaceElevated,
        hintStyle: const TextStyle(color: NexoraColors.textMuted),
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
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: NexoraColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: NexoraColors.textPrimary,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: NexoraColors.borderSubtle),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: NexoraColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: NexoraColors.bgSurface,
        indicatorColor: NexoraColors.primary.withOpacity(0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? NexoraColors.primary
                : NexoraColors.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: isSelected
                ? NexoraColors.primary
                : NexoraColors.textSecondary,
          );
        }),
      ),
    );
  }
}
