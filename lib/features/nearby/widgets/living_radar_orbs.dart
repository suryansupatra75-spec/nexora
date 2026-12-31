import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ble/ble_models.dart';
import '../../../core/theme/nexora_colors.dart';
import '../../profile/presentation/profile_photo_view.dart';

/// A printed-dial style radar. Real discovered profiles sit around the dial;
/// spacing is illustrative, not a measured distance or bearing.
class LivingRadarOrbs extends StatefulWidget {
  const LivingRadarOrbs({
    super.key,
    required this.isActive,
    required this.signals,
    this.isTabVisible = true,
    this.onSignalTap,
  });

  final bool isActive;
  final bool isTabVisible;
  final List<NearbySignal> signals;
  final ValueChanged<NearbySignal>? onSignalTap;

  @override
  State<LivingRadarOrbs> createState() => _LivingRadarOrbsState();
}

class _LivingRadarOrbsState extends State<LivingRadarOrbs>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _reduceMotion = false;
  bool get _shouldAnimate =>
      widget.isActive && widget.isTabVisible && !_reduceMotion;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  void _syncAnimation() {
    if (_shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!_shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didUpdateWidget(covariant LivingRadarOrbs oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _initialFor(NearbySignal signal) {
    final name = signal.displayName.trim();
    if (name.isEmpty) return 'N';
    return String.fromCharCode(name.runes.first).toUpperCase();
  }

  Widget _buildOrbAvatar({
    required NearbySignal signal,
    required Color accent,
    required double orbSize,
    required int cacheWidth,
  }) {
    final initial = _initialFor(signal);
    final onTap = widget.onSignalTap;
    return Semantics(
      button: onTap != null,
      label: signal.displayName,
      child: GestureDetector(
        onTap: onTap == null ? null : () => onTap(signal),
        child: Container(
          width: orbSize,
          height: orbSize,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: accent,
            shape: BoxShape.circle,
            border: Border.all(color: context.palette.primary, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: context.palette.primary,
                offset: const Offset(1.5, 2),
                blurRadius: 0,
              ),
            ],
          ),
          child: ClipOval(
            child: ProfilePhotoView(
              source: signal.avatarPath,
              cacheWidth: cacheWidth > 0 ? cacheWidth : null,
              width: orbSize,
              height: orbSize,
              fallback: Container(
                color: context.palette.bgSurface,
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: TextStyle(
                    color: context.palette.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    // Scan order changes on every advertisement. Keep the seats stable.
    final ordered = [...widget.signals]..sort((a, b) {
        final byName = a.displayName.compareTo(b.displayName);
        return byName == 0 ? a.ephemeralId.compareTo(b.ephemeralId) : byName;
      });
    final visibleSignals = ordered.take(6).toList(growable: false);
    final total = visibleSignals.length;

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final radarSize = math.min(
            220.0,
            constraints.maxWidth.isFinite ? constraints.maxWidth : 220.0,
          );
          final center = radarSize / 2;
          final orbSize = math.min(46.0, radarSize * 0.22);
          final cacheWidth = (orbSize * dpr).round();
          final orbs = <Widget>[
            for (var i = 0; i < total; i++)
              _buildOrbAvatar(
                signal: visibleSignals[i],
                accent: i.isEven
                    ? context.palette.secondary
                    : context.palette.bgSurface,
                orbSize: orbSize,
                cacheWidth: cacheWidth,
              ),
          ];

          return SizedBox(
            width: radarSize,
            height: radarSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) => CustomPaint(
                      painter: _RadarDialPainter(
                        colors: context.palette,
                        active: widget.isActive,
                        animating: _shouldAnimate,
                        progress: (_controller.value * 4) % 1.0,
                      ),
                    ),
                  ),
                ),
                Container(
                  width: radarSize * 0.25,
                  height: radarSize * 0.25,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: widget.isActive
                        ? context.palette.primary
                        : context.palette.bgSurface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.palette.primary,
                      width: 1.5,
                    ),
                  ),
                  child: RotationTransition(
                    turns: _controller.drive(Tween<double>(begin: 0, end: 4)),
                    child: Icon(
                      Icons.radar_rounded,
                      color: widget.isActive
                          ? context.palette.bgSurface
                          : context.palette.primary,
                      size: radarSize * 0.13,
                    ),
                  ),
                ),
                for (var i = 0; i < total; i++)
                  Positioned.fill(
                    key: ValueKey(visibleSignals[i].ephemeralId),
                    child: AnimatedBuilder(
                      animation: _controller,
                      child: orbs[i],
                      builder: (context, child) {
                        final angle = 2 *
                            math.pi *
                            (_controller.value + i / total - 0.25);
                        return Center(
                          child: Transform.translate(
                            offset: Offset.fromDirection(
                              angle,
                              center * 0.90 * 0.69,
                            ),
                            child: child,
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RadarDialPainter extends CustomPainter {
  final NexoraPalette colors;
  const _RadarDialPainter({
    required this.colors,
    required this.active,
    required this.animating,
    required this.progress,
  });

  final bool active;
  final bool animating;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) * 0.45;
    final ink = colors.primary;

    final disc = Paint()..color = colors.bgSurface.withOpacity(0.23);
    canvas.drawCircle(center, radius, disc);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = ink;
    canvas.drawCircle(center, radius, stroke);
    final rings = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = ink.withOpacity(active ? 0.72 : 0.38);
    canvas.drawCircle(center, radius * 0.69, rings);
    canvas.drawCircle(center, radius * 0.38, rings);

    // The small engraved tick marks give the dial a printed, tactile edge.
    // These marks are decorative instrument graduations, never peer locations.
    final ticks = Paint()
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round
      ..color = ink.withOpacity(0.72);
    for (var i = 0; i < 48; i++) {
      final angle = i * math.pi * 2 / 48;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final tickLength = i % 4 == 0 ? 6.0 : 3.0;
      canvas.drawLine(
        center + direction * (radius - tickLength),
        center + direction * radius,
        ticks,
      );
    }

    final crosshair = Paint()
      ..strokeWidth = 0.8
      ..color = ink.withOpacity(0.35);
    canvas.drawLine(
      center - Offset(radius * 0.86, 0),
      center + Offset(radius * 0.86, 0),
      crosshair,
    );
    canvas.drawLine(
      center - Offset(0, radius * 0.86),
      center + Offset(0, radius * 0.86),
      crosshair,
    );

    if (animating) {
      final pulse = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ink.withOpacity((1 - progress) * 0.55);
      canvas.drawCircle(center, radius * (0.18 + 0.79 * progress), pulse);

      final sweep = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = colors.secondary;
      final tip = center +
          Offset.fromDirection(
            progress * math.pi * 2 - math.pi * 0.25,
            radius + 4,
          );
      canvas.drawCircle(tip, 5, Paint()..color = ink);
      canvas.drawCircle(tip, 3.5, Paint()..color = colors.secondary);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius + 4),
        -math.pi / 2 + progress * math.pi * 2,
        math.pi * 0.25,
        false,
        sweep,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarDialPainter oldDelegate) =>
      colors.dark != oldDelegate.colors.dark ||
      active != oldDelegate.active ||
      animating != oldDelegate.animating ||
      progress != oldDelegate.progress;
}
