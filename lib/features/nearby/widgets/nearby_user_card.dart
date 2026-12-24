import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../profile/domain/user_profile.dart';

enum NearbyConnectionState { none, pending, connected }

/// Screen 06 — Tappable Nearby User Profile Card.
/// Never renders raw rotating BLE identifiers as display names.
class NearbyUserCard extends StatelessWidget {
  const NearbyUserCard({
    super.key,
    required this.profile,
    this.sharedInterests = const [],
    this.connectionState = NearbyConnectionState.none,
    required this.onViewProfile,
    this.onConnect,
  });

  final UserProfile profile;
  final List<String> sharedInterests;
  final NearbyConnectionState connectionState;
  final VoidCallback onViewProfile;
  final VoidCallback? onConnect;

  @override
  Widget build(BuildContext context) {
    final trimmedName = profile.displayName.trim();
    final safeName = trimmedName.isEmpty ? 'NEXORA Member' : trimmedName;
    final initial = safeName[0].toUpperCase();
    final topSkills = profile.skills.take(3).toList();

    final connectLabel = switch (connectionState) {
      NearbyConnectionState.connected => 'Connected',
      NearbyConnectionState.pending => 'Pending',
      NearbyConnectionState.none => 'Connect',
    };

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: NexoraColors.primary.withOpacity(0.35)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onViewProfile,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: NexoraColors.primary.withOpacity(0.2),
                    backgroundImage: profile.avatarUrl != null
                        ? NetworkImage(profile.avatarUrl!)
                        : null,
                    child: profile.avatarUrl == null
                        ? Text(
                            initial,
                            style: const TextStyle(
                              color: NexoraColors.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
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
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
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
                        const Text(
                          'Seen recently · Nearby',
                          style: TextStyle(
                            color: NexoraColors.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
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
                    height: 1.35,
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
                        (skill) => Chip(
                          label: Text(
                            skill,
                            style: const TextStyle(fontSize: 11),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
              ],
              if (sharedInterests.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Shared: ${sharedInterests.take(3).join(' · ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: NexoraColors.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 12),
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
                    child: connectionState == NearbyConnectionState.none
                        ? ElevatedButton(
                            onPressed: onConnect,
                            child: Text(connectLabel),
                          )
                        : OutlinedButton(
                            onPressed: null,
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
