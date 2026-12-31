import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ble/ble_service.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import '../network/domain/network_models.dart';
import '../profile/domain/user_profile.dart';
import '../profile/presentation/profile_photo_view.dart';
import 'chat_screen.dart';
import 'chat_attachment.dart';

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

    final unreadTotal = widget.networkRepository.acceptedConnections.fold<int>(
      0,
      (total, member) =>
          total + widget.networkRepository.unreadCountFrom(member.id),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 18,
                            height: 5,
                            color: context.palette.secondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${connections.length} conversations',
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'The inbox.',
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontFamily: 'NexoraEditorial',
                          fontSize: 31,
                          height: 1.08,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: context.palette.accent,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: context.palette.borderSubtle),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  child: Text(
                    '$unreadTotal unread',
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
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
          if (connections.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: NexoraStateCard(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'No conversations yet',
                message:
                    'Accept a connection request in Network to start a private conversation.',
                accentColor: context.palette.primary,
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: connections.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final member = connections[index];
                final thread = widget.networkRepository.messagesWith(
                  member.id,
                );
                final lastMessage = thread.isNotEmpty
                    ? (ChatAttachment.parse(thread.last.body)?.label ??
                        thread.last.body)
                    : member.headline;
                final unread = widget.networkRepository.unreadCountFrom(
                  member.id,
                );
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                  ),
                  minVerticalPadding: 14,
                  leading: ProfileAvatar(
                    name: member.displayName,
                    source: member.avatarUrl,
                    size: 42,
                    fontSize: 16,
                  ),
                  title: Text(
                    member.displayName,
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Text(
                    lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.palette.textSecondary,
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
                          decoration: BoxDecoration(
                            color: context.palette.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$unread',
                            style: TextStyle(
                              color: context.palette.bgSurface,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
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
        ],
      ),
    );
  }
}
