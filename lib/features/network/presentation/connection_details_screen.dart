import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../messages/chat_screen.dart';
import '../../nearby/widgets/nearby_user_card.dart';
import '../../profile/domain/user_profile.dart';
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
  });

  final ConnectionMember member;
  final String currentUserId;
  final NetworkRepository networkRepository;

  @override
  Widget build(BuildContext context) {
    final initial = member.displayName.isNotEmpty
        ? member.displayName[0].toUpperCase()
        : 'N';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Connection'),
        actions: [
          IconButton(
            tooltip: 'Safety options',
            onPressed: () {
              showSafetyActionSheet(
                context: context,
                member: member,
                repository: networkRepository,
              );
            },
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
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: NexoraColors.primary.withOpacity(0.2),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: NexoraColors.textPrimary,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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
              onTap: () {
                showSafetyActionSheet(
                  context: context,
                  member: member,
                  repository: networkRepository,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
