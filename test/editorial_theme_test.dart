import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/theme/nexora_colors.dart';
import 'package:nexora/core/theme/nexora_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

void main() {
  test('editorial typography and surfaces are shared across the app', () {
    final theme = NexoraTheme.editorial();
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, NexoraColors.bgCanvas);
    expect(theme.textTheme.displayLarge?.fontFamily, 'NexoraPoster');
    expect(theme.textTheme.headlineMedium?.fontFamily, 'NexoraEditorial');
    expect(theme.colorScheme.primary, NexoraColors.primary);
    expect(theme.navigationBarTheme.indicatorColor, NexoraColors.accent);
  });

  test('primary actions and readable paper body text meet AA contrast', () {
    expect(
      _contrast(NexoraColors.textPrimary, NexoraColors.bgCanvas),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(NexoraColors.textSecondary, NexoraColors.bgSurface),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(NexoraColors.bgSurface, NexoraColors.primary),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(NexoraColors.textPrimary, NexoraColors.accent),
      greaterThanOrEqualTo(4.5),
    );
  });
}
