import 'dart:async';
import '../../../core/ble/ble_models.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../network/domain/network_models.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_photo_view.dart';
import 'digital_handshake.dart';

enum NearbyConnectionState { none, incoming, pending, connected }

/// Screen 06 — Tappable Nearby User Profile Card.
/// Never renders raw rotating BLE identifiers as display names.
class NearbyUserCard extends StatelessWidget {
  const NearbyUserCard({
    super.key,
    required this.profile,
    this.sharedInterests = const [],
    this.connectionState = NearbyConnectionState.none,
    this.seenLabel,
    this.thumbnail,
    required this.onViewProfile,
    this.onConnect,
    this.onDecline,
    this.networkRepository,
    this.signal,
  });

  final UserProfile profile;
  final List<String> sharedInterests;
  final NearbyConnectionState connectionState;
  final String? seenLabel;
  final String? thumbnail;
  final VoidCallback onViewProfile;
  final VoidCallback? onConnect;
  final VoidCallback? onDecline;
  final NetworkRepository? networkRepository;
  final NearbySignal? signal;

  @override
  Widget build(BuildContext context) {
    final trimmedName = profile.displayName.trim();
    final safeName = trimmedName.isEmpty ? 'NEXORA Member' : trimmedName;
    final topSkills = profile.skills.take(3).toList();

    final isConnected = connectionState == NearbyConnectionState.connected;
    final repository = networkRepository;
    void openHandshake() {
      if (repository == null) return;
      showDigitalHandshake(
        context: context,
        repository: repository,
        profile: profile,
        thumbnail: thumbnail,
        onConfirm: onConnect,
      );
    }

    final connect =
        repository != null && onConnect != null ? openHandshake : onConnect;
    final connectLabel = switch (connectionState) {
      NearbyConnectionState.connected => 'Connected',
      NearbyConnectionState.pending => 'Pending',
      NearbyConnectionState.incoming => 'Accept',
      NearbyConnectionState.none =>
        repository == null ? 'Connect' : 'Handshake',
    };

    final effectiveSeenLabel =
        (seenLabel != null && seenLabel!.trim().isNotEmpty)
            ? seenLabel!.trim()
            : 'Seen recently · Nearby';

    final outlinedAction = OutlinedButton.styleFrom(
      foregroundColor: context.palette.primary,
      side: BorderSide(color: context.palette.primary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
      ),
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    );
    final primaryAction = ElevatedButton.styleFrom(
      foregroundColor: context.palette.bgSurface,
      backgroundColor: context.palette.primary,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
      ),
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    );

    return Card(
      color: context.palette.bgSurface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: context.palette.primary, width: 1.15),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onViewProfile,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: context.palette.accent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: context.palette.primary,
                        width: 1.1,
                      ),
                    ),
                    child: ProfileAvatar(
                      name: safeName,
                      source: profile.avatarUrl,
                      thumbnail: thumbnail,
                      size: 50,
                      fontSize: 20,
                      showBorder: false,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          safeName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            height: 1.12,
                            letterSpacing: -0.35,
                          ),
                        ),
                        if (profile.roleLabel.endsWith(' card'))
                          Text(profile.roleLabel),
                        if (signal != null) OpenStatus(signal: signal!),
                        if (profile.headline.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            profile.headline,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.palette.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              color: context.palette.textMuted,
                              size: 13,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                effectiveSeenLabel,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.palette.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (profile.showBio && profile.bio.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  profile.bio,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
              if (topSkills.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: topSkills
                      .map(
                        (skill) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: context.palette.bgSurfaceElevated,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: context.palette.borderSubtle,
                            ),
                          ),
                          child: Text(
                            skill,
                            style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              if (sharedInterests.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Shared: ${sharedInterests.take(3).join(' · ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (connectionState == NearbyConnectionState.incoming) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: context.palette.accent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: context.palette.primary,
                    ),
                  ),
                  child: Text(
                    'Wants to connect with you',
                    style: TextStyle(
                      color: context.palette.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 13),
              Divider(color: context.palette.primary.withOpacity(0.25)),
              const SizedBox(height: 9),
              if (connectionState == NearbyConnectionState.incoming &&
                  onDecline != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: outlinedAction,
                        onPressed: onDecline,
                        child: const Text('Decline'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: primaryAction,
                        onPressed: connect,
                        child: Text(connectLabel),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.center,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: context.palette.primary,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: onViewProfile,
                    child: const Text('View Profile'),
                  ),
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: outlinedAction,
                        onPressed: onViewProfile,
                        child: const Text('View Profile'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: connectionState == NearbyConnectionState.none ||
                              connectionState == NearbyConnectionState.incoming
                          ? ElevatedButton(
                              style: primaryAction,
                              onPressed: connect,
                              child: Text(connectLabel),
                            )
                          : OutlinedButton(
                              style: outlinedAction,
                              onPressed: isConnected
                                  ? onViewProfile
                                  : repository == null
                                      ? null
                                      : openHandshake,
                              child: Text(connectLabel),
                            ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class OpenStatus extends StatefulWidget {
  const OpenStatus({required this.signal, super.key});
  final NearbySignal signal;
  @override
  State<OpenStatus> createState() => _OpenStatusState();
}

class _OpenStatusState extends State<OpenStatus> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(OpenStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signal.openUntil != oldWidget.signal.openUntil ||
        widget.signal.openFor != oldWidget.signal.openFor) _schedule();
  }

  void _schedule() {
    timer?.cancel();
    final now = DateTime.now();
    if (widget.signal.openAt(now).isEmpty) return;
    timer = Timer(
        Duration(
          milliseconds: widget.signal.openUntil - now.millisecondsSinceEpoch,
        ), () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.signal.openAt(DateTime.now());
    if (value.isEmpty || timer?.isActive != true) {
      return const SizedBox.shrink();
    }
    return Text(
      'Open · $value',
      style: TextStyle(
        color: context.palette.primary,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
