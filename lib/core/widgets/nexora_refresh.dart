import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/nexora_colors.dart';

/// Let the indicator complete a visible sweep even on fast local reads.
class NexoraRefresh extends StatelessWidget {
  const NexoraRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return RefreshIndicator(
      color: context.palette.primary,
      backgroundColor: context.palette.accent,
      displacement: 52,
      strokeWidth: 3,
      notificationPredicate: (notice) =>
          notice.depth == 0 && notice.metrics.axis == Axis.vertical,
      onRefresh: () async {
        try {
          await Future.wait<void>([
            if (!reduced)
              Future<void>.delayed(const Duration(milliseconds: 850)),
            Future<void>.sync(onRefresh).timeout(const Duration(seconds: 15)),
          ]);
        } catch (_) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Refresh interrupted. Pull down to retry.'),
            ),
          );
        }
      },
      child: child,
    );
  }
}
