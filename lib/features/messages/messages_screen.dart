import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ble/ble_service.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import '../network/domain/network_models.dart';
import '../profile/domain/user_profile.dart';
import '../profile/presentation/profile_photo_view.dart';
import 'chat_screen.dart';

/// Tab 4: Messages list matching Stitch (`NEXORA - Messages`).
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({
    super.key,
    required this.currentUserId,
    required this.networkRepository,
    this.bleService,
    this.currentProfile,
  });

  final String currentUserId;
  final NetworkRepository networkRepository;
  final BleService? bleService;
  final UserProfile? currentProfile;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _searchController = TextEditingController();
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.networkRepository.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final connections = widget.networkRepository.acceptedConnections
        .where(
          (m) => query.isEmpty || m.displayName.toLowerCase().contains(query),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                hintText: 'Search conversations...',
              ),
            ),
          ),
          Expanded(
            child: connections.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: NexoraStateCard(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'No conversations yet',
                      message:
                          'Accept a connection request in Network to start a private conversation.',
                      accentColor: NexoraColors.accent,
                    ),
                  )
                : ListView.separated(
                    itemCount: connections.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 70),
                    itemBuilder: (context, index) {
                      final member = connections[index];
                      final thread = widget.networkRepository.messagesWith(
                        member.id,
                      );
                      final lastMessage = thread.isNotEmpty
                          ? thread.last.body
                          : member.headline;
                      final unread = widget.networkRepository.unreadCountFrom(
                        member.id,
                      );
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        minVerticalPadding: 14,
                        leading: ProfileAvatar(
                          name: member.displayName,
                          source: member.avatarUrl,
                          size: 42,
                          fontSize: 15,
                        ),
                        title: Text(
                          member.displayName,
                          style: const TextStyle(
                            color: NexoraColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: NexoraColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        trailing: unread > 0
                            ? Container(
                                constraints: const BoxConstraints(
                                  minWidth: 20,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: NexoraColors.primary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$unread',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              )
                            : null,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ChatScreen(
                                member: member,
                                currentUserId: widget.currentUserId,
                                networkRepository: widget.networkRepository,
                                bleService: widget.bleService,
                                currentProfile: widget.currentProfile,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
