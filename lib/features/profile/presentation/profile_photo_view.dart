import 'dart:convert';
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

  Widget _buildFallback(BuildContext context) {
    return fallback ??
        SizedBox(
          width: width,
          height: height,
          child: ColoredBox(color: context.palette.bgSurfaceElevated),
        );
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = (source ?? '').trim();
    if (trimmed.isEmpty) {
      return _buildFallback(context);
    }
    if (trimmed.startsWith('snapshot:')) {
      try {
        return Image.memory(
          base64Decode(trimmed.substring(9)),
          width: width,
          height: height,
          fit: fit,
          cacheWidth: cacheWidth,
          errorBuilder: (_, __, ___) => _buildFallback(context),
        );
      } catch (_) {
        return _buildFallback(context);
      }
    }
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('https://')) {
      return Image.network(
        trimmed,
        width: width,
        height: height,
        cacheWidth: cacheWidth,
        fit: fit,
        frameBuilder: (context, child, frame, synchronous) =>
            frame == null ? _buildFallback(context) : child,
        errorBuilder: (_, __, ___) => _buildFallback(context),
      );
    }
    if (lower.startsWith('http://')) {
      return _buildFallback(context);
    }
    return Image.file(
      File(trimmed.replaceFirst(RegExp(r'^file://'), '')),
      width: width,
      height: height,
      cacheWidth: cacheWidth,
      fit: fit,
      errorBuilder: (_, __, ___) => _buildFallback(context),
    );
  }
}

/// Photos remain the member's own. Initials use our mustard identity colour.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.source,
    this.size = 48,
    this.fontSize = 18,
    this.showBorder = true,
    this.thumbnail,
  });

  final String name;
  final String? source;
  final double size;
  final double fontSize;
  final bool showBorder;
  final String? thumbnail;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial =
        trimmed.isNotEmpty ? trimmed.characters.first.toUpperCase() : 'N';
    final fallback = Center(
      child: Text(
        initial,
        style: TextStyle(
          color: context.palette.textPrimary,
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
        color: context.palette.accent,
        shape: BoxShape.circle,
        border: showBorder
            ? Border.all(color: context.palette.textPrimary, width: 1.3)
            : null,
      ),
      child: ClipOval(
        child: ProfilePhotoView(
          source: source,
          width: size,
          height: size,
          cacheWidth: decodeWidth > 0 ? decodeWidth : null,
          fallback:
              thumbnail != null && thumbnail != source && thumbnail!.isNotEmpty
                  ? ProfilePhotoView(
                      source: thumbnail,
                      cacheWidth: decodeWidth,
                      fallback: fallback,
                    )
                  : fallback,
        ),
      ),
    );
  }
}

/// A geometric editorial cover when the member has not supplied a photo.
class ProfileCoverFallback extends StatelessWidget {
  const ProfileCoverFallback({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.palette.accent,
      child: CustomPaint(
        painter: const _EditorialCoverPainter(),
        child: child,
      ),
    );
  }
}

class _EditorialCoverPainter extends CustomPainter {
  const _EditorialCoverPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = NexoraColors.primary;
    final height = size.height;
    canvas.drawCircle(
      Offset(size.width * .09, height * .18),
      height * .86,
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * .6,
          -height * .3,
          height * 1.15,
          height * 1.8,
        ),
        Radius.circular(height * .52),
      ),
      paint..color = NexoraColors.secondary,
    );
    final stroke = Paint()
      ..color = NexoraColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (var i = 0; i < 3; i++) {
      final shift = i * height * .12;
      canvas.drawLine(
        Offset(size.width * .23 + shift, height),
        Offset(size.width * .56 + shift, 0),
        stroke,
      );
    }
    canvas.drawCircle(
      Offset(size.width * .5, height * .5),
      height * .38,
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _EditorialCoverPainter oldDelegate) => false;
}
