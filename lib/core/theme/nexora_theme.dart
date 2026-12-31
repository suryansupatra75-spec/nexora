import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'nexora_colors.dart';
import 'motion.dart';

/// A human editorial visual language, not a reskinned dark dashboard.
abstract final class NexoraTheme {
  static ThemeData editorial() => _light;
  static ThemeData dark() => _dark;
  static final _light = _build(false);
  static final _dark = _build(true);

  static ThemeData _build(bool dark) {
    final colors = NexoraPalette(dark);
    final brightness = dark ? Brightness.dark : Brightness.light;
    final icons = dark ? Brightness.light : Brightness.dark;
    final colorScheme =
        (dark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
      primary: colors.primary,
      onPrimary: colors.bgSurface,
      primaryContainer: colors.primarySoft,
      onPrimaryContainer: colors.primary,
      secondary: colors.secondary,
      onSecondary: dark ? colors.bgSurface : colors.textPrimary,
      secondaryContainer: colors.secondarySoft,
      onSecondaryContainer: colors.textPrimary,
      tertiary: colors.accentInk,
      tertiaryContainer: colors.accent,
      onTertiaryContainer: colors.textPrimary,
      surface: colors.bgSurface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      error: colors.error,
      onError: dark ? colors.bgSurface : Colors.white,
      outline: colors.borderFocus,
      outlineVariant: colors.borderSubtle,
    );
    final textTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: 'NexoraPoster',
        fontSize: 48,
        fontWeight: FontWeight.w700,
        height: .98,
        letterSpacing: -1.1,
        color: colors.textPrimary,
      ),
      displayMedium: TextStyle(
        fontFamily: 'NexoraPoster',
        fontSize: 40,
        fontWeight: FontWeight.w700,
        height: 1,
        letterSpacing: -.7,
        color: colors.textPrimary,
      ),
      displaySmall: TextStyle(
        fontFamily: 'NexoraEditorial',
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.12,
        color: colors.textPrimary,
      ),
      headlineLarge: TextStyle(
        fontFamily: 'NexoraEditorial',
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.14,
        color: colors.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'NexoraEditorial',
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.18,
        color: colors.textPrimary,
      ),
      headlineSmall: TextStyle(
        fontFamily: 'NexoraEditorial',
        fontSize: 21,
        fontWeight: FontWeight.w700,
        height: 1.24,
        color: colors.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: colors.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: colors.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: colors.textSecondary,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: colors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: colors.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: colors.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: colors.textPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: colors.textSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: colors.textMuted,
      ),
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );
    final inputBorder = BorderSide(color: colors.borderSubtle);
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
      brightness: brightness,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: colors.bgCanvas,
      canvasColor: colors.bgCanvas,
      splashFactory: InkRipple.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.bgCanvas,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: icons,
          statusBarBrightness: brightness,
          systemNavigationBarColor: colors.bgCanvas,
          systemNavigationBarIconBrightness: icons,
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'NexoraEditorial',
          fontSize: 22,
          fontWeight: FontWeight.w700,
          height: 1.2,
          color: colors.textPrimary,
        ),
      ),
      cardTheme: CardTheme(
        color: colors.bgSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.bgSurface,
        hintStyle: TextStyle(color: colors.textMuted, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: inputShape,
        enabledBorder: inputShape,
        focusedBorder: inputShape.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 1.7),
        ),
        errorBorder: inputShape.copyWith(
          borderSide: BorderSide(color: colors.error),
        ),
        focusedErrorBorder: inputShape.copyWith(
          borderSide: BorderSide(color: colors.error, width: 1.7),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.bgSurface,
        selectedColor: colors.accent,
        disabledColor: colors.bgSurfaceElevated,
        side: BorderSide(color: colors.borderSubtle),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: colors.textPrimary,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: colors.textPrimary,
        ),
        checkmarkColor: colors.primary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: colors.primary,
          foregroundColor: colors.bgSurface,
          disabledBackgroundColor: colors.bgSurfaceElevated,
          disabledForegroundColor: colors.textMuted,
          minimumSize: const Size(48, 50),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.bgSurface,
          minimumSize: const Size(48, 50),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(48, 50),
          side: BorderSide(color: colors.primary, width: 1.2),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(48, 48),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.accent,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.textPrimary, width: 1.2),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.bgSurface,
        modalBackgroundColor: colors.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: colors.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.bgSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.primary,
        textColor: colors.textPrimary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      ),
      dividerTheme: DividerThemeData(
        color: colors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: colors.primary,
        contentTextStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colors.bgSurface,
        ),
        actionTextColor: colors.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: colors.secondary,
        textColor: dark ? colors.bgSurface : colors.textPrimary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        indicatorColor: dark ? const Color(0xFFF4C842) : colors.accent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 10,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: dark
                ? (selected ? colors.textPrimary : colors.textMuted)
                : (selected ? colors.bgSurface : colors.sage),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: dark
                ? (selected ? colors.bgCanvas : colors.textPrimary)
                : (selected ? colors.textPrimary : colors.bgSurface),
          );
        }),
      ),
    );
  }
}
