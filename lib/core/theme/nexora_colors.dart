import 'package:flutter/material.dart';

/// Canonical color tokens pinned from docs/DESIGN.md.
abstract final class NexoraColors {
  static const Color bgCanvas = Color(0xFF060A14);
  static const Color bgSurface = Color(0xFF0C1322);
  static const Color bgSurfaceElevated = Color(0xFF121C32);

  static const Color borderSubtle = Color(0xFF1E293B);
  static const Color borderHairline = Color(0x14FFFFFF);
  static const Color borderFocus = Color(0xFF3B82F6);
  static const Color surfaceOverlay = Color(0x0AFFFFFF);

  static const Color primary = Color(0xFF3B82F6);
  static const Color primaryHover = Color(0xFF60A5FA);
  static const Color primarySoft = Color(0x1F3B82F6);
  static const Color secondary = Color(0xFF8B5CF6);
  static const Color secondarySoft = Color(0x248B5CF6);
  static const Color accent = Color(0xFF38BDF8);

  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
}
