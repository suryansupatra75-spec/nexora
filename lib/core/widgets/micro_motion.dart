import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/nexora_colors.dart';

/// Paint-only press response. The child retains its own semantics and gestures.
class PressFeedback extends StatefulWidget {
  const PressFeedback({super.key, required this.child});
  final Widget child;
  @override
  State<PressFeedback> createState() => _PressFeedbackState();
}

class _PressFeedbackState extends State<PressFeedback> {
  bool down = false;
  void change(bool next) {
    if (next != down) setState(() => down = next);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => change(true),
        onPointerUp: (_) => change(false),
        onPointerCancel: (_) => change(false),
        onPointerMove: (event) {
          if (event.delta.distance > 4) change(false);
        },
        child: AnimatedScale(
          scale: down && !MediaQuery.disableAnimationsOf(context) ? .965 : 1,
          duration: Duration(milliseconds: down ? 80 : 175),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      );
}

class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.child,
    this.from = const Offset(0, .12),
    this.active = true,
  });
  final Widget child;
  final Offset from;
  final bool active;
  @override
  Widget build(BuildContext context) {
    if (!active || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 280),
      tween: Tween(begin: 0.0, end: 1.0),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, t, body) => Opacity(
        opacity: t,
        child: FractionalTranslation(
          translation: from * (1 - t),
          child: Transform.scale(scale: .96 + .04 * t, child: body),
        ),
      ),
    );
  }
}

class ShimmerBlock extends StatefulWidget {
  const ShimmerBlock({super.key, this.height = 94});
  final double height;
  @override
  State<ShimmerBlock> createState() => _ShimmerBlockState();
}

class _ShimmerBlockState extends State<ShimmerBlock>
    with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.stop();
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _loop,
            builder: (_, __) {
              final x = 4 * _loop.value - 2;
              return Container(
                height: widget.height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    begin: Alignment(x - 1, -.3),
                    end: Alignment(x + 1, .3),
                    colors: [
                      context.palette.bgSurfaceElevated,
                      context.palette.bgSurface,
                      context.palette.bgSurfaceElevated,
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
}

void celebrateConnection(BuildContext context) {
  HapticFeedback.mediumImpact();
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned.fill(
      child: IgnorePointer(
        child: SafeArea(
          child: Align(
            alignment: const Alignment(0, -.72),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 1350),
              onEnd: () {
                if (entry.mounted) entry.remove();
              },
              child: Material(
                color: context.palette.primary,
                elevation: 4,
                borderRadius: const BorderRadius.all(Radius.circular(30)),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.handshake_rounded,
                        color: context.palette.accent,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Handshake complete',
                          style: TextStyle(
                            color: context.palette.bgSurface,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              builder: (_, t, body) {
                final enter = Curves.easeOutBack
                    .transform((t * 4).clamp(0.0, 1.0).toDouble());
                final leave = Curves.easeIn
                    .transform(((t - .75) * 4).clamp(0.0, 1.0).toDouble());
                return Opacity(
                  opacity: 1 - leave,
                  child: Transform.translate(
                    offset: Offset(0, 16 * (1 - enter) - 16 * leave),
                    child: Transform.scale(
                      scale: .65 + .35 * enter,
                      child: body,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
}

class NearbyHandoff extends StatelessWidget {
  const NearbyHandoff({super.key});
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration:
                  reduced ? Duration.zero : const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (_, t, child) => Transform.translate(
                offset: Offset((t - 1) * 18, 0),
                child: Transform.scale(scale: .75 + t * .25, child: child),
              ),
              child: Icon(Icons.share_rounded, color: context.palette.primary),
            ),
            const SizedBox(width: 10),
            const Flexible(child: Text('Opening nearby sharing…')),
          ],
        ),
      ),
    );
  }
}

class ExpandableCopy extends StatefulWidget {
  const ExpandableCopy({super.key, required this.text, required this.style});
  final String text;
  final TextStyle style;
  @override
  State<ExpandableCopy> createState() => _ExpandableCopyState();
}

class _ExpandableCopyState extends State<ExpandableCopy> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final painter = TextPainter(
            text: TextSpan(text: widget.text, style: widget.style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 2,
          )..layout(maxWidth: box.maxWidth);
          final overflow = painter.didExceedMaxLines;
          painter.dispose();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSize(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topLeft,
                child: Text(
                  widget.text,
                  maxLines: expanded ? null : 2,
                  overflow:
                      expanded ? TextOverflow.visible : TextOverflow.ellipsis,
                  style: widget.style,
                ),
              ),
              if (overflow)
                TextButton.icon(
                  onPressed: () => setState(() => expanded = !expanded),
                  icon: AnimatedRotation(
                    turns: expanded ? .5 : 0,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    child: const Icon(Icons.expand_more),
                  ),
                  label: Text(expanded ? 'Show less' : 'Read more'),
                ),
            ],
          );
        },
      );
}
