import 'package:flutter/material.dart';

/// A short paper-like lift, with the outgoing page receding slightly.
class EditorialTransition extends PageTransitionsBuilder {
  const EditorialTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final ease = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return ScaleTransition(
      scale: secondaryAnimation.drive(Tween<double>(begin: 1, end: .982)),
      child: FadeTransition(
        opacity: ease,
        child: SlideTransition(
          position: ease.drive(
            Tween<Offset>(begin: const Offset(0, .045), end: Offset.zero),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Keep the IndexedStack mounted so changing tabs never restarts discovery.
class TabReveal extends StatefulWidget {
  const TabReveal({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  State<TabReveal> createState() => _TabRevealState();
}

class _TabRevealState extends State<TabReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 235),
    value: 1,
  );
  double _direction = 1;
  @override
  void didUpdateWidget(covariant TabReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _direction = widget.index > oldWidget.index ? 1 : -1;
      _time.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final ease = _time.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: reduced
          ? const AlwaysStoppedAnimation(1.0)
          : ease.drive(Tween<double>(begin: .72, end: 1)),
      child: SlideTransition(
        position: reduced
            ? const AlwaysStoppedAnimation(Offset.zero)
            : ease.drive(
                Tween<Offset>(
                  begin: Offset(.038 * _direction, 0),
                  end: Offset.zero,
                ),
              ),
        child: widget.child,
      ),
    );
  }
}
