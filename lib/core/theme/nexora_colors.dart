import 'package:flutter/material.dart';

/// NEXORA editorial edition: ink, paper, forest, marigold and persimmon.
/// Yellow is an accent surface, never low-contrast body text on paper.
abstract final class NexoraColors {
  static const Color bgCanvas = Color(0xFFF5EFE2);
  static const Color bgSurface = Color(0xFFFFFBF2);
  static const Color bgSurfaceElevated = Color(0xFFE8E0D1);
  static const Color borderSubtle = Color(0x33181B17);
  static const Color borderHairline = Color(0x1F181B17);
  static const Color borderFocus = Color(0xFF183C32);
  static const Color surfaceOverlay = Color(0x14181B17);

  static const Color primary = Color(0xFF183C32);
  static const Color primaryHover = Color(0xFF102E25);
  static const Color primarySoft = Color(0xFFDCE7DA);
  static const Color secondary = Color(0xFFE05B2E);
  static const Color secondarySoft = Color(0xFFF7D9C7);
  static const Color accent = Color(0xFFF4C842);
  static const Color accentInk = Color(0xFF725211);
  static const Color rose = Color(0xFFEBC6C1);
  static const Color sage = Color(0xFFB8C9AC);

  static const Color textPrimary = Color(0xFF181B17);
  static const Color textSecondary = Color(0xFF46554B);
  static const Color textMuted = Color(0xFF6A6E61);

  static const Color success = Color(0xFF286441);
  static const Color warning = Color(0xFF8B4E13);
  static const Color error = Color(0xFFAE3428);
}

/// The palette follows the nearest Material theme, including dialogs and overlays.
extension EditorialColors on BuildContext {
  NexoraPalette get palette => Theme.of(this).brightness == Brightness.dark
      ? const NexoraPalette(true)
      : const NexoraPalette(false);
}

class NexoraPalette {
  const NexoraPalette(this.dark);
  final bool dark;
  Color get bgCanvas => dark ? const Color(0xFF101916) : NexoraColors.bgCanvas;
  Color get bgSurface =>
      dark ? const Color(0xFF192520) : NexoraColors.bgSurface;
  Color get bgSurfaceElevated =>
      dark ? const Color(0xFF25362F) : NexoraColors.bgSurfaceElevated;
  Color get borderSubtle =>
      dark ? const Color(0x48DBEDE2) : NexoraColors.borderSubtle;
  Color get borderHairline =>
      dark ? const Color(0x29DBEDE2) : NexoraColors.borderHairline;
  Color get borderFocus =>
      dark ? const Color(0xFFA2E2C3) : NexoraColors.borderFocus;
  Color get surfaceOverlay =>
      dark ? const Color(0x1AE7F8EF) : NexoraColors.surfaceOverlay;
  Color get primary => dark ? const Color(0xFFA2E2C3) : NexoraColors.primary;
  Color get primaryHover =>
      dark ? const Color(0xFFC3EFD9) : NexoraColors.primaryHover;
  Color get primarySoft =>
      dark ? const Color(0xFF263F34) : NexoraColors.primarySoft;
  Color get secondary =>
      dark ? const Color(0xFFFFA27A) : NexoraColors.secondary;
  Color get secondarySoft =>
      dark ? const Color(0xFF4A3026) : NexoraColors.secondarySoft;
  Color get accent => dark ? const Color(0xFF684C0D) : NexoraColors.accent;
  Color get accentInk =>
      dark ? const Color(0xFFFFDC81) : NexoraColors.accentInk;
  Color get rose => dark ? const Color(0xFF57343D) : NexoraColors.rose;
  Color get sage => dark ? const Color(0xFF324D40) : NexoraColors.sage;
  Color get textPrimary =>
      dark ? const Color(0xFFFAF4E8) : NexoraColors.textPrimary;
  Color get textSecondary =>
      dark ? const Color(0xFFD1DCD3) : NexoraColors.textSecondary;
  Color get textMuted =>
      dark ? const Color(0xFFA9BEB2) : NexoraColors.textMuted;
  Color get success => dark ? const Color(0xFF98E8AF) : NexoraColors.success;
  Color get warning => dark ? const Color(0xFFFFCB86) : NexoraColors.warning;
  Color get error => dark ? const Color(0xFFFFACA7) : NexoraColors.error;
}
