import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../nearby/widgets/nearby_user_card.dart';
import '../domain/user_profile.dart';
import 'photo_gallery_lightbox.dart';
import 'profile_photo_view.dart';

/// Screen 07 — Public User Profile.
/// Never exposes private emails, phone numbers, hidden links, or location.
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

  void _openReadOnlyLightbox(BuildContext context, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoGalleryLightbox(
          photos: profile.galleryPaths,
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trimmedName = profile.displayName.trim();
    final safeName = trimmedName.isEmpty ? 'NEXORA Member' : trimmedName;
    final visibleLinks = profile.publicSocialLinks;
    final isConnected = connectionState == NearbyConnectionState.connected;
    final isIncoming = connectionState == NearbyConnectionState.incoming;
    final canTapConnect =
        connectionState == NearbyConnectionState.none || isIncoming;
    final pills = <String>[
      if (profile.availabilityTag.isNotEmpty) profile.availabilityTag,
      if (profile.roleLabel.isNotEmpty) profile.roleLabel,
      if (profile.statusLabel.isNotEmpty) profile.statusLabel,
    ];

    return Scaffold(
      backgroundColor: NexoraColors.bgCanvas,
      appBar: AppBar(
        backgroundColor: NexoraColors.bgCanvas,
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
          SizedBox(
            height: 184,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 140,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ProfilePhotoView(
                        source: profile.coverUrl,
                        fit: BoxFit.cover,
                        fallback: const ProfileCoverFallback(),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              NexoraColors.bgCanvas.withOpacity(0.6),
                            ],
                          ),
                        ),
                      ),
                    ],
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
                    child: ProfileAvatar(
                      name: safeName,
                      source: profile.avatarUrl,
                      size: 80,
                      fontSize: 28,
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
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '@${profile.effectiveHandle}',
                  style: const TextStyle(
                    color: NexoraColors.textMuted,
                    fontSize: 13,
                  ),
                ),
                if (profile.headline.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    profile.headline,
                    style: const TextStyle(
                      color: NexoraColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
                if (pills.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: pills
                        .map((label) => _QuietPill(label: label))
                        .toList(growable: false),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: canTapConnect
                          ? ElevatedButton(
                              onPressed: onConnect,
                              child: Text(isIncoming ? 'Accept' : 'Connect'),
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
              ],
            ),
          ),
          if (profile.galleryPaths.isNotEmpty) ...[
            const SizedBox(height: 22),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _SectionTitle('Photos'),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: profile.galleryPaths.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: () => _openReadOnlyLightbox(context, index),
                    child: Container(
                      width: 96,
                      height: 112,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: NexoraColors.borderSubtle),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ProfilePhotoView(
                        source: profile.galleryPaths[index],
                        fit: BoxFit.cover,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (profile.showBio && profile.bio.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const _SectionTitle('About'),
                  const SizedBox(height: 8),
                  Text(
                    profile.bio,
                    style: TextStyle(
                      color: NexoraColors.textPrimary.withOpacity(0.85),
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ],
                if (profile.skills.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const _SectionTitle('Skills'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: profile.skills
                        .map((skill) => _QuietPill(label: skill))
                        .toList(growable: false),
                  ),
                ],
                if (profile.interests.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const _SectionTitle('Interests'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: profile.interests
                        .map((interest) => _QuietPill(label: interest))
                        .toList(growable: false),
                  ),
                ],
                if (profile.showExperience &&
                    profile.experienceSummary.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const _SectionTitle('Experience'),
                  const SizedBox(height: 8),
                  Text(
                    profile.experienceSummary,
                    style: const TextStyle(
                      color: NexoraColors.textSecondary,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ],
                if (visibleLinks.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const _SectionTitle('Social Links'),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  for (var i = 0; i < visibleLinks.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.link_rounded,
                        color: NexoraColors.textSecondary,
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
                  const Divider(height: 1),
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
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _QuietPill extends StatelessWidget {
  const _QuietPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: NexoraColors.bgSurfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: NexoraColors.borderSubtle),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: NexoraColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
