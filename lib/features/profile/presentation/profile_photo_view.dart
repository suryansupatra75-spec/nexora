import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';

/// Renders either a local app-private gallery file or an `https://` URL
/// with a graceful fallback when missing or unreadable.
class ProfilePhotoView extends StatelessWidget {
  const ProfilePhotoView({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheWidth,
    this.fallback,
  });

  final String? source;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final Widget? fallback;

  Widget _buildFallback() {
    return fallback ??
        SizedBox(
          width: width,
          height: height,
          child: const ColoredBox(color: NexoraColors.bgSurfaceElevated),
        );
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = (source ?? '').trim();
    if (trimmed.isEmpty) {
      return _buildFallback();
    }
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('https://')) {
      return Image.network(
        trimmed,
        width: width,
        height: height,
        cacheWidth: cacheWidth,
        fit: fit,
        errorBuilder: (_, __, ___) => _buildFallback(),
      );
    }
    if (lower.startsWith('http://')) {
      return _buildFallback();
    }
    return Image.file(
      File(trimmed),
      width: width,
      height: height,
      cacheWidth: cacheWidth,
      fit: fit,
      errorBuilder: (_, __, ___) => _buildFallback(),
    );
  }
}

/// Flat `#121C32` circular avatar with `1px #1E293B` ring and smart photo
/// rendering. Avoids gradient-orb fallbacks.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.source,
    this.size = 48,
    this.fontSize = 18,
    this.showBorder = true,
  });

  final String name;
  final String? source;
  final double size;
  final double fontSize;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'N';
    final fallback = Center(
      child: Text(
        initial,
        style: TextStyle(
          color: NexoraColors.textPrimary,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final decodeWidth = (size * dpr).round();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: NexoraColors.bgSurfaceElevated,
        shape: BoxShape.circle,
        border: showBorder
            ? Border.all(color: NexoraColors.borderSubtle, width: 1)
            : null,
      ),
      child: ClipOval(
        child: ProfilePhotoView(
          source: source,
          width: size,
          height: size,
          cacheWidth: decodeWidth > 0 ? decodeWidth : null,
          fallback: fallback,
        ),
      ),
    );
  }
}

/// Calm flat surface cover placeholder with subtle hairline framing.
class ProfileCoverFallback extends StatelessWidget {
  const ProfileCoverFallback({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: NexoraColors.bgSurface,
      child: CustomPaint(
        painter: const _SubtleGridPainter(),
        child: child,
      ),
    );
  }
}

class _SubtleGridPainter extends CustomPainter {
  const _SubtleGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = NexoraColors.borderSubtle.withOpacity(0.35)
      ..strokeWidth = 1;
    const step = 28.0;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
