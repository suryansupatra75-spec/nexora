import 'package:flutter/material.dart';

import '../theme/nexora_colors.dart';

class NexoraLogo extends StatelessWidget {
  const NexoraLogo({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/nexora.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: true,
    );
  }
}

/// Keep the shell mounted while local data restores behind the entrance.
class NexoraEntrance extends StatefulWidget {
  const NexoraEntrance({super.key, required this.child});

  final Widget child;

  @override
  State<NexoraEntrance> createState() => _NexoraEntranceState();
}

class _NexoraEntranceState extends State<NexoraEntrance> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    final animate = !_done && !MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: animate,
          child: widget.child,
        ),
        if (animate)
          TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 1080),
            tween: Tween(begin: 0, end: 1),
            onEnd: () {
              if (mounted) setState(() => _done = true);
            },
            builder: (context, t, child) {
              final arrive = const Interval(0, .60, curve: Curves.easeOutBack)
                  .transform(t);
              final leave =
                  const Interval(.78, 1, curve: Curves.easeInOut).transform(t);
              return AbsorbPointer(
                child: Opacity(
                  opacity: 1 - leave,
                  child: ColoredBox(
                    color: context.palette.dark
                        ? context.palette.bgCanvas
                        : context.palette.primary,
                    child: Center(
                      child: Transform.translate(
                        offset: Offset(0, 34 * (1 - arrive) - 24 * leave),
                        child: Transform.scale(
                          scale: .64 + .36 * arrive,
                          child: Transform.rotate(
                            angle: -.19 * (1 - arrive),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
            child: Semantics(
              label: 'Opening Nexora',
              child: const NexoraLogo(size: 100),
            ),
          ),
      ],
    );
  }
}
