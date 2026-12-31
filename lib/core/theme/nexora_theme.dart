import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'nexora_colors.dart';
import 'motion.dart';

/// A human editorial visual language, not a reskinned dark dashboard.
abstract final class NexoraTheme {
  static ThemeData editorial() {
    const colorScheme = ColorScheme.light(
      primary: NexoraColors.primary,
      onPrimary: NexoraColors.bgSurface,
      primaryContainer: NexoraColors.primarySoft,
      onPrimaryContainer: NexoraColors.primary,
      secondary: NexoraColors.secondary,
      onSecondary: NexoraColors.textPrimary,
      secondaryContainer: NexoraColors.secondarySoft,
      onSecondaryContainer: NexoraColors.textPrimary,
      tertiary: NexoraColors.accentInk,
      tertiaryContainer: NexoraColors.accent,
      onTertiaryContainer: NexoraColors.textPrimary,
      surface: NexoraColors.bgSurface,
      onSurface: NexoraColors.textPrimary,
      onSurfaceVariant: NexoraColors.textSecondary,
      error: NexoraColors.error,
      onError: Colors.white,
      outline: NexoraColors.borderFocus,
      outlineVariant: NexoraColors.borderSubtle,
    );
    const textTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: 'NexoraPoster',
        fontSize: 48,
        fontWeight: FontWeight.w700,
        height: .98,
        letterSpacing: -1.1,
        color: NexoraColors.textPrimary,
      ),
      displayMedium: TextStyle(
        fontFamily: 'NexoraPoster',
        fontSize: 40,
        fontWeight: FontWeight.w700,
        height: 1,
        letterSpacing: -.7,
        color: NexoraColors.textPrimary,
      ),
      displaySmall: TextStyle(
        fontFamily: 'NexoraEditorial',
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.12,
        color: NexoraColors.textPrimary,
      ),
      headlineLarge: TextStyle(
        fontFamily: 'NexoraEditorial',
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.14,
        color: NexoraColors.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'NexoraEditorial',
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.18,
        color: NexoraColors.textPrimary,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'NexoraEditorial',
        fontSize: 21,
        fontWeight: FontWeight.w700,
        height: 1.24,
        color: NexoraColors.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: NexoraColors.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: NexoraColors.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: NexoraColors.textSecondary,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: NexoraColors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: NexoraColors.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: NexoraColors.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: NexoraColors.textPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: NexoraColors.textSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: NexoraColors.textMuted,
      ),
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );
    const inputBorder = BorderSide(color: NexoraColors.borderSubtle);
    final inputShape = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: inputBorder,
    );

    return ThemeData(
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: EditorialTransition(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: NexoraColors.bgCanvas,
      canvasColor: NexoraColors.bgCanvas,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: NexoraColors.bgCanvas,
        foregroundColor: NexoraColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: NexoraColors.bgCanvas,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'NexoraEditorial',
          fontSize: 22,
          fontWeight: FontWeight.w700,
          height: 1.2,
          color: NexoraColors.textPrimary,
        ),
      ),
      cardTheme: CardTheme(
        color: NexoraColors.bgSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: NexoraColors.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NexoraColors.bgSurface,
        hintStyle: const TextStyle(color: NexoraColors.textMuted, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: inputShape,
        enabledBorder: inputShape,
        focusedBorder: inputShape.copyWith(
          borderSide: const BorderSide(color: NexoraColors.primary, width: 1.7),
        ),
        errorBorder: inputShape.copyWith(
          borderSide: const BorderSide(color: NexoraColors.error),
        ),
        focusedErrorBorder: inputShape.copyWith(
          borderSide: const BorderSide(color: NexoraColors.error, width: 1.7),
        ),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: NexoraColors.bgSurface,
        selectedColor: NexoraColors.accent,
        disabledColor: NexoraColors.bgSurfaceElevated,
        side: BorderSide(color: NexoraColors.borderSubtle),
        shape: StadiumBorder(),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: NexoraColors.textPrimary,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: NexoraColors.textPrimary,
        ),
        checkmarkColor: NexoraColors.primary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: NexoraColors.primary,
          foregroundColor: NexoraColors.bgSurface,
          disabledBackgroundColor: NexoraColors.bgSurfaceElevated,
          disabledForegroundColor: NexoraColors.textMuted,
          minimumSize: const Size(48, 50),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: NexoraColors.primary,
          foregroundColor: NexoraColors.bgSurface,
          minimumSize: const Size(48, 50),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: NexoraColors.primary,
          minimumSize: const Size(48, 50),
          side: const BorderSide(color: NexoraColors.primary, width: 1.2),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: NexoraColors.primary,
          minimumSize: const Size(48, 48),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: NexoraColors.accent,
        foregroundColor: NexoraColors.textPrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: NexoraColors.textPrimary, width: 1.2),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: NexoraColors.bgSurface,
        modalBackgroundColor: NexoraColors.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: NexoraColors.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: NexoraColors.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: NexoraColors.primary,
        textColor: NexoraColors.textPrimary,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      ),
      dividerTheme: const DividerThemeData(
        color: NexoraColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: NexoraColors.primary,
        contentTextStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: NexoraColors.bgSurface,
        ),
        actionTextColor: NexoraColors.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: NexoraColors.secondary,
        textColor: NexoraColors.textPrimary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        indicatorColor: NexoraColors.accent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 10,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? NexoraColors.bgSurface : NexoraColors.sage,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? NexoraColors.textPrimary : NexoraColors.bgSurface,
          );
        }),
      ),
    );
  }

  /// Compatibility alias for clients that still reference the old theme name.
  static ThemeData dark() => editorial();
}
