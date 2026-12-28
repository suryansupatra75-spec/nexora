import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ble/ble_models.dart';
import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/nexora_logo.dart';
import '../../profile/presentation/profile_photo_view.dart';

/// Animated Living Network radar showing nearby peers as glowing photo orbs
/// smoothly pulled toward the center while BLE discovery is active.
class LivingRadarOrbs extends StatefulWidget {
  const LivingRadarOrbs({
    super.key,
    required this.isActive,
    required this.signals,
    this.onSignalTap,
  });

  final bool isActive;
  final List<NearbySignal> signals;
  final ValueChanged<NearbySignal>? onSignalTap;

  @override
  State<LivingRadarOrbs> createState() => _LivingRadarOrbsState();
}

class _LivingRadarOrbsState extends State<LivingRadarOrbs>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    if (widget.isActive) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant LivingRadarOrbs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isActive && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _initialFor(NearbySignal signal) {
    final name = signal.displayName.trim();
    if (name.isEmpty) return 'N';
    return name.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    const double radarSize = 220;
    const double center = radarSize / 2;
    const double orbSize = 40;
    final visibleSignals = widget.signals.take(6).toList(growable: false);

    return SizedBox(
      width: radarSize,
      height: radarSize,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          final pulseRadius = 60 + (t * 140);
          final pulseOpacity = widget.isActive ? (1.0 - t) * 0.45 : 0.0;

          return Stack(
            alignment: Alignment.center,
            children: [
              // Animated pulse ring when discovery is active
              if (widget.isActive)
                Container(
                  width: pulseRadius,
                  height: pulseRadius,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: NexoraColors.primary.withOpacity(pulseOpacity),
                      width: 1.5,
                    ),
                  ),
                ),
              // Outer radar ring
              Container(
                width: 204,
                height: 204,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: NexoraColors.primary.withOpacity(
                      widget.isActive ? 0.30 : 0.18,
                    ),
                  ),
                ),
              ),
              // Middle radar ring
              Container(
                width: 144,
                height: 144,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: NexoraColors.secondary.withOpacity(
                      widget.isActive ? 0.32 : 0.20,
                    ),
                  ),
                ),
              ),
              // Inner hub ring
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: NexoraColors.bgSurfaceElevated.withOpacity(0.82),
                  border: Border.all(
                    color: NexoraColors.primary.withOpacity(
                      widget.isActive ? 0.55 : 0.30,
                    ),
                  ),
                  boxShadow: widget.isActive
                      ? [
                          BoxShadow(
                            color: NexoraColors.primary.withOpacity(0.24),
                            blurRadius: 18,
                            spreadRadius: 2,
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: child,
              ),
              // Nearby people orbs pulled gently toward center
              for (var i = 0; i < visibleSignals.length; i++)
                _buildOrb(
                  signal: visibleSignals[i],
                  index: i,
                  total: visibleSignals.length,
                  baseProgress: t,
                  center: center,
                  orbSize: orbSize,
                ),
            ],
          );
        },
        child: const NexoraLogo(size: 34),
      ),
    );
  }

  Widget _buildOrb({
    required NearbySignal signal,
    required int index,
    required int total,
    required double baseProgress,
    required double center,
    required double orbSize,
  }) {
    final angleStep = (2 * math.pi) / math.max(1, total);
    final baseAngle = -math.pi / 2 + (index * angleStep);
    final phase =
        widget.isActive ? (baseProgress + (index / total)) % 1.0 : 0.0;
    final pullCurve = Curves.easeInOutCubic.transform(phase);

    // Drag inward from outer ring (92px) toward inner hub (44px)
    final radius = widget.isActive ? 92.0 - (pullCurve * 48.0) : 84.0;
    final angle = baseAngle + (widget.isActive ? pullCurve * 0.25 : 0.0);

    final dx = math.cos(angle) * radius;
    final dy = math.sin(angle) * radius;

    double opacity = 1.0;
    double scale = 1.0;
    if (widget.isActive) {
      if (phase < 0.12) {
        opacity = phase / 0.12;
        scale = 0.75 + (opacity * 0.25);
      } else if (phase > 0.80) {
        opacity = (1.0 - phase) / 0.20;
        scale = 0.65 + (opacity * 0.35);
      } else {
        scale = 1.0 - (pullCurve * 0.15);
      }
    }

    final initial = _initialFor(signal);
    final accent =
        index.isEven ? NexoraColors.primary : NexoraColors.secondary;

    return Positioned(
      left: center + dx - (orbSize / 2),
      top: center + dy - (orbSize / 2),
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: scale.clamp(0.55, 1.05),
          child: GestureDetector(
            onTap: widget.onSignalTap == null
                ? null
                : () => widget.onSignalTap!(signal),
            child: Container(
              width: orbSize,
              height: orbSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: accent, width: 1.8),
                boxShadow: [
                  BoxShadow(
                    color: accent.withOpacity(0.35),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: ClipOval(
                child: ProfilePhotoView(
                  source: signal.avatarPath,
                  width: orbSize,
                  height: orbSize,
                  fallback: Container(
                    color: NexoraColors.bgSurfaceElevated,
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: NexoraColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
