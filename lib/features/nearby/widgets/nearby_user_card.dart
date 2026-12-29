import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_photo_view.dart';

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
    required this.onViewProfile,
    this.onConnect,
    this.onDecline,
  });

  final UserProfile profile;
  final List<String> sharedInterests;
  final NearbyConnectionState connectionState;
  final String? seenLabel;
  final VoidCallback onViewProfile;
  final VoidCallback? onConnect;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    final trimmedName = profile.displayName.trim();
    final safeName = trimmedName.isEmpty ? 'NEXORA Member' : trimmedName;
    final topSkills = profile.skills.take(3).toList();

    final isConnected = connectionState == NearbyConnectionState.connected;
    final connectLabel = switch (connectionState) {
      NearbyConnectionState.connected => 'Connected',
      NearbyConnectionState.pending => 'Pending',
      NearbyConnectionState.incoming => 'Accept',
      NearbyConnectionState.none => 'Connect',
    };

    final effectiveSeenLabel =
        (seenLabel != null && seenLabel!.trim().isNotEmpty)
            ? seenLabel!.trim()
            : 'Seen recently · Nearby';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onViewProfile,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProfileAvatar(
                    name: safeName,
                    source: profile.avatarUrl,
                    size: 48,
                    fontSize: 18,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          safeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: NexoraColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                            letterSpacing: -0.15,
                          ),
                        ),
                        if (profile.headline.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            profile.headline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: NexoraColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: NexoraColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                effectiveSeenLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: NexoraColors.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: [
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
                  style: const TextStyle(
                    color: NexoraColors.textSecondary,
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
                            color: NexoraColors.bgSurfaceElevated,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            skill,
                            style: const TextStyle(
                              color: NexoraColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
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
                  style: const TextStyle(
                    color: NexoraColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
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
                    color: NexoraColors.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: NexoraColors.primary.withOpacity(0.24),
                    ),
                  ),
                  child: const Text(
                    'Wants to connect with you',
                    style: TextStyle(
                      color: NexoraColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (connectionState == NearbyConnectionState.incoming &&
                  onDecline != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onDecline,
                        child: const Text('Decline'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: onConnect,
                        child: Text(connectLabel),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.center,
                  child: TextButton(
                    onPressed: onViewProfile,
                    child: const Text('View Profile'),
                  ),
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onViewProfile,
                        child: const Text('View Profile'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: connectionState == NearbyConnectionState.none ||
                              connectionState == NearbyConnectionState.incoming
                          ? ElevatedButton(
                              onPressed: onConnect,
                              child: Text(connectLabel),
                            )
                          : OutlinedButton(
                              onPressed: isConnected ? onViewProfile : null,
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
