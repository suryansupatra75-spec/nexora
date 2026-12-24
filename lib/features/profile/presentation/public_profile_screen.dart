import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../nearby/widgets/nearby_user_card.dart';
import '../domain/user_profile.dart';

/// Screen 07 — Public User Profile.
/// Never exposes private emails, phone numbers, hidden links, or exact location.
class PublicProfileScreen extends StatelessWidget {
  const PublicProfileScreen({
    super.key,
    required this.profile,
    this.connectionState = NearbyConnectionState.none,
    this.onConnect,
    this.onMessage,
    this.onSafetyMenu,
  });

  final UserProfile profile;
  final NearbyConnectionState connectionState;
  final VoidCallback? onConnect;
  final VoidCallback? onMessage;
  final VoidCallback? onSafetyMenu;

  @override
  Widget build(BuildContext context) {
    final trimmedName = profile.displayName.trim();
    final safeName = trimmedName.isEmpty ? 'NEXORA Member' : trimmedName;
    final initial = safeName[0].toUpperCase();
    final visibleLinks = profile.publicSocialLinks;
    final isConnected = connectionState == NearbyConnectionState.connected;

    return Scaffold(
      appBar: AppBar(
        title: Text(safeName),
        actions: [
          if (onSafetyMenu != null)
            IconButton(
              tooltip: 'Report or block user',
              onPressed: onSafetyMenu,
              icon: const Icon(Icons.more_vert_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // Cover banner with overlapping avatar
          SizedBox(
            height: 176,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 132,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: NexoraColors.bgSurfaceElevated,
                    gradient: profile.coverUrl == null
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              NexoraColors.bgSurfaceElevated,
                              NexoraColors.bgSurface,
                            ],
                          )
                        : null,
                    image: profile.coverUrl != null
                        ? DecorationImage(
                            image: NetworkImage(profile.coverUrl!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: NexoraColors.bgCanvas,
                      shape: BoxShape.circle,
                    ),
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: NexoraColors.primary.withOpacity(0.22),
                      backgroundImage: profile.avatarUrl != null
                          ? NetworkImage(profile.avatarUrl!)
                          : null,
                      child: profile.avatarUrl == null
                          ? Text(
                              initial,
                              style: const TextStyle(
                                color: NexoraColors.textPrimary,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Text(
                  safeName,
                  style: const TextStyle(
                    color: NexoraColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (profile.headline.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    profile.headline,
                    style: const TextStyle(
                      color: NexoraColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
                if (profile.roleLabel.isNotEmpty ||
                    profile.statusLabel.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (profile.roleLabel.isNotEmpty)
                        Chip(label: Text(profile.roleLabel)),
                      if (profile.statusLabel.isNotEmpty)
                        Chip(label: Text(profile.statusLabel)),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: connectionState == NearbyConnectionState.none
                          ? ElevatedButton(
                              onPressed: onConnect,
                              child: const Text('Connect'),
                            )
                          : OutlinedButton(
                              onPressed: null,
                              child: Text(
                                isConnected ? 'Connected' : 'Pending',
                              ),
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isConnected ? onMessage : null,
                        icon: Icon(
                          isConnected
                              ? Icons.chat_bubble_outline_rounded
                              : Icons.lock_outline_rounded,
                          size: 18,
                        ),
                        label: const Text('Message'),
                      ),
                    ),
                  ],
                ),
                if (profile.showBio && profile.bio.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const _SectionTitle('About'),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        profile.bio,
                        style: const TextStyle(
                          color: NexoraColors.textSecondary,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ],
                if (profile.skills.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const _SectionTitle('Skills'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: profile.skills
                        .map((skill) => Chip(label: Text(skill)))
                        .toList(),
                  ),
                ],
                if (profile.interests.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const _SectionTitle('Interests'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: profile.interests
                        .map((interest) => Chip(label: Text(interest)))
                        .toList(),
                  ),
                ],
                if (profile.showExperience &&
                    profile.experienceSummary.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const _SectionTitle('Experience'),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        profile.experienceSummary,
                        style: const TextStyle(
                          color: NexoraColors.textSecondary,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ],
                if (visibleLinks.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const _SectionTitle('Social Links'),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < visibleLinks.length; i++) ...[
                          if (i > 0) const Divider(),
                          ListTile(
                            leading: const Icon(
                              Icons.link_rounded,
                              color: NexoraColors.accent,
                            ),
                            title: Text(visibleLinks[i].label),
                            subtitle: Text(
                              '${visibleLinks[i].platform.label}'
                              ' · ${visibleLinks[i].url}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: NexoraColors.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
