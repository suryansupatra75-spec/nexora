import 'package:flutter/material.dart';

import '../theme/nexora_colors.dart';

/// Shared paper-card empty and status treatments.
class NexoraStateCard extends StatelessWidget {
  const NexoraStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.accentColor,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: context.palette.accent,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: context.palette.borderSubtle),
              ),
              child: Icon(
                icon,
                color: accentColor == context.palette.accent
                    ? context.palette.textPrimary
                    : accentColor ?? context.palette.primary,
                size: 20,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontFamily: 'NexoraEditorial',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  height: 1.45,
                ),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
