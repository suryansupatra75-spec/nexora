import 'dart:async';

import 'package:flutter/material.dart';

import '../../features/profile/presentation/profile_photo_view.dart';
import '../theme/nexora_colors.dart';

/// Top floating notification orb pill with the sender's profile photo.
///
/// Positioned inside the top safe area so it never blocks the bottom chat
/// composer or navigation bar.
class TopNotificationOrb {
  TopNotificationOrb._();

  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  static void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _activeEntry?.remove();
    _activeEntry = null;
  }

  static void show(
    BuildContext context, {
    required String title,
    required String body,
    String? avatarUrl,
    String? actionLabel,
    VoidCallback? onTap,
    Duration duration = const Duration(milliseconds: 3600),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    dismiss();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _TopOrbToast(
        title: title,
        body: body,
        avatarUrl: avatarUrl,
        actionLabel: actionLabel,
        onTap: () {
          dismiss();
          onTap?.call();
        },
        onDismiss: dismiss,
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
    _dismissTimer = Timer(duration, dismiss);
  }
}

class _TopOrbToast extends StatefulWidget {
  const _TopOrbToast({
    required this.title,
    required this.body,
    required this.onTap,
    required this.onDismiss,
    this.avatarUrl,
    this.actionLabel,
  });

  final String title;
  final String body;
  final String? avatarUrl;
  final String? actionLabel;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  State<_TopOrbToast> createState() => _TopOrbToastState();
}

class _TopOrbToastState extends State<_TopOrbToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top + 8;
    return Positioned(
      top: topPad,
      left: 14,
      right: 14,
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: Material(
            color: Colors.transparent,
            child: Dismissible(
              key: const ValueKey('nexora_top_orb_toast'),
              direction: DismissDirection.up,
              onDismissed: (_) => widget.onDismiss(),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: widget.onTap,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
                  decoration: BoxDecoration(
                    color: NexoraColors.bgSurfaceElevated.withOpacity(0.96),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: NexoraColors.primary.withOpacity(0.45),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.42),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: NexoraColors.primaryHover,
                            width: 1.5,
                          ),
                        ),
                        child: ProfileAvatar(
                          name: widget.title,
                          source: widget.avatarUrl,
                          size: 36,
                          fontSize: 14,
                          showBorder: false,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: NexoraColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (widget.body.isNotEmpty) ...[
                              const SizedBox(height: 1),
                              Text(
                                widget.body,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: NexoraColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (widget.actionLabel != null &&
                          widget.actionLabel!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: NexoraColors.primary.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            widget.actionLabel!,
                            style: const TextStyle(
                              color: NexoraColors.primaryHover,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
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
