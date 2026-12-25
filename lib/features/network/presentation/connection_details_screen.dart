import 'package:flutter/material.dart';

import '../../../core/ble/ble_service.dart';
import '../../../core/theme/nexora_colors.dart';
import '../../messages/chat_screen.dart';
import '../../nearby/widgets/nearby_user_card.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_photo_view.dart';
import '../../profile/presentation/public_profile_screen.dart';
import '../domain/network_models.dart';
import 'safety_sheet.dart';

/// Screen 15 — Connection Details.
/// Relationship actions execute through [NetworkRepository], never hardcoded.
class ConnectionDetailsScreen extends StatelessWidget {
  const ConnectionDetailsScreen({
    super.key,
    required this.member,
    required this.currentUserId,
    required this.networkRepository,
    this.bleService,
    this.currentProfile,
  });

  final ConnectionMember member;
  final String currentUserId;
  final NetworkRepository networkRepository;
  final BleService? bleService;
  final UserProfile? currentProfile;

  Future<void> _openSafety(BuildContext context) async {
    final blocked = await showSafetyActionSheet(
      context: context,
      member: member,
      repository: networkRepository,
    );
    if (blocked && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Connection'),
        actions: [
          IconButton(
            tooltip: 'Safety options',
            onPressed: () => _openSafety(context),
            icon: const Icon(Icons.more_vert_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  ProfileAvatar(
                    name: member.displayName,
                    source: member.avatarUrl,
                    size: 72,
                    fontSize: 26,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    member.displayName,
                    style: const TextStyle(
                      color: NexoraColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    member.headline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: NexoraColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  if (member.sharedInterest.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Chip(label: Text('Shared: ${member.sharedInterest}')),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ChatScreen(
                                  member: member,
                                  currentUserId: currentUserId,
                                  networkRepository: networkRepository,
                                  bleService: bleService,
                                  currentProfile: currentProfile,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Message'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            final profile = UserProfile(
                              id: member.id,
                              displayName: member.displayName,
                              headline: member.headline,
                              avatarUrl: member.avatarUrl,
                              bio: member.bio,
                              handle: member.handle,
                              skills: member.skills,
                              interests: member.interests,
                            );
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PublicProfileScreen(
                                  profile: profile,
                                  connectionState:
                                      NearbyConnectionState.connected,
                                  onMessage: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ChatScreen(
                                          member: member,
                                          currentUserId: currentUserId,
                                          networkRepository: networkRepository,
                                          bleService: bleService,
                                          currentProfile: currentProfile,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                          child: const Text('View Profile'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: NexoraColors.error.withOpacity(0.4)),
            ),
            child: ListTile(
              leading: const Icon(
                Icons.block_rounded,
                color: NexoraColors.error,
              ),
              title: const Text(
                'Block or Report',
                style: TextStyle(color: NexoraColors.error),
              ),
              onTap: () => _openSafety(context),
            ),
          ),
        ],
      ),
    );
  }
}
