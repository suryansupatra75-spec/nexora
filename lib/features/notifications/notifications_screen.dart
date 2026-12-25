import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ble/ble_service.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import '../network/domain/network_models.dart';
import '../profile/domain/user_profile.dart';

enum NotificationCategory {
  connectionRequest,
  connectionAccepted,
  connectionDeclined,
  message,
  opportunityInterest,
  skillExchange,
  account,
}

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.createdAt,
    this.memberId = '',
    this.isRead = false,
  });

  final String id;
  final NotificationCategory category;
  final String title;
  final String body;
  final DateTime createdAt;
  final String memberId;
  final bool isRead;

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      category: category,
      title: title,
      body: body,
      createdAt: createdAt,
      memberId: memberId,
      isRead: isRead ?? this.isRead,
    );
  }
}

/// Screen 16 — Notifications Center.
/// Streams live notifications from [NetworkRepository] with inline
/// Accept / Decline actions for pending incoming connection requests.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    this.initialNotifications = const [],
    this.networkRepository,
    this.bleService,
    this.currentProfile,
    this.onOpenMember,
  });

  final List<AppNotificationItem> initialNotifications;
  final NetworkRepository? networkRepository;
  final BleService? bleService;
  final UserProfile? currentProfile;
  final void Function(ConnectionMember member)? onOpenMember;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late List<AppNotificationItem> _localItems;
  StreamSubscription<void>? _sub;

  @override
  void initState() {
    super.initState();
    _localItems = List<AppNotificationItem>.from(widget.initialNotifications);
    _sub = widget.networkRepository?.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  List<AppNotificationItem> get _items {
    final repo = widget.networkRepository;
    if (repo == null) return _localItems;
    return repo.notifications
        .map(
          (n) => AppNotificationItem(
            id: n.id,
            category: switch (n.kind) {
              NetworkNotificationKind.connectionRequest =>
                NotificationCategory.connectionRequest,
              NetworkNotificationKind.connectionAccepted =>
                NotificationCategory.connectionAccepted,
              NetworkNotificationKind.connectionDeclined =>
                NotificationCategory.connectionDeclined,
              NetworkNotificationKind.message => NotificationCategory.message,
            },
            title: n.title,
            body: n.body,
            createdAt: n.createdAt,
            memberId: n.memberId,
            isRead: n.isRead,
          ),
        )
        .toList();
  }

  Future<void> _respond(
    AppNotificationItem item, {
    required bool accept,
  }) async {
    final repo = widget.networkRepository;
    if (repo == null || item.memberId.isEmpty) return;
    final member = repo.memberById(item.memberId);
    if (member == null) return;
    if (accept) {
      await repo.acceptRequest(member.id);
    } else {
      await repo.declineRequest(member.id);
    }
    await repo.markNotificationRead(item.id);
    final ble = widget.bleService;
    final me = widget.currentProfile;
    if (ble != null && me != null && member.ephemeralId.isNotEmpty) {
      await ble.sendPeerAction(
        targetEphemeralId: member.ephemeralId,
        type: accept ? 'acc' : 'dec',
        displayName: me.displayName,
        headline: accept ? me.headline : '',
        handle: accept ? me.effectiveHandle : '',
      );
    }
  }

  void _markAllRead() {
    final repo = widget.networkRepository;
    if (repo != null) {
      repo.markAllNotificationsRead();
      return;
    }
    setState(() {
      _localItems = _localItems.map((n) => n.copyWith(isRead: true)).toList();
    });
  }

  void _markRead(int index, AppNotificationItem current) {
    if (current.isRead) return;
    final repo = widget.networkRepository;
    if (repo != null) {
      repo.markNotificationRead(current.id);
      return;
    }
    setState(() {
      _localItems[index] = current.copyWith(isRead: true);
    });
  }

  IconData _iconFor(NotificationCategory category) {
    return switch (category) {
      NotificationCategory.connectionRequest => Icons.person_add_outlined,
      NotificationCategory.connectionAccepted => Icons.people_outline_rounded,
      NotificationCategory.connectionDeclined => Icons.person_off_outlined,
      NotificationCategory.message => Icons.chat_bubble_outline_rounded,
      NotificationCategory.opportunityInterest => Icons.explore_outlined,
      NotificationCategory.skillExchange => Icons.swap_horiz_rounded,
      NotificationCategory.account => Icons.shield_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final hasUnread = items.any((n) => !n.isRead);
    final repo = widget.networkRepository;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: items.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: NexoraStateCard(
                icon: Icons.notifications_none_rounded,
                title: 'No notifications yet',
                message:
                    'Connection requests, messages, opportunity interests, and skill swaps will appear here.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                final member = (repo != null && item.memberId.isNotEmpty)
                    ? repo.memberById(item.memberId)
                    : null;
                final canRespond =
                    item.category == NotificationCategory.connectionRequest &&
                        member != null &&
                        member.status == ConnectionStatus.pending &&
                        member.isIncoming;

                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: item.isRead
                          ? NexoraColors.borderSubtle
                          : NexoraColors.primary.withOpacity(0.5),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          onTap: () {
                            _markRead(index, item);
                            final canOpen = item.category ==
                                    NotificationCategory.connectionAccepted ||
                                item.category ==
                                    NotificationCategory.connectionDeclined ||
                                item.category == NotificationCategory.message;
                            if (canOpen &&
                                member != null &&
                                widget.onOpenMember != null) {
                              widget.onOpenMember!(member);
                            }
                          },
                          leading: CircleAvatar(
                            backgroundColor: item.isRead
                                ? NexoraColors.bgSurfaceElevated
                                : NexoraColors.primary.withOpacity(0.18),
                            child: Icon(
                              _iconFor(item.category),
                              color: item.isRead
                                  ? NexoraColors.textMuted
                                  : NexoraColors.primary,
                            ),
                          ),
                          title: Text(
                            item.title,
                            style: TextStyle(
                              color: NexoraColors.textPrimary,
                              fontWeight: item.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            item.body,
                            style: const TextStyle(
                              color: NexoraColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          trailing: item.isRead
                              ? null
                              : Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: NexoraColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                        ),
                        if (canRespond)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () =>
                                        _respond(item, accept: true),
                                    child: const Text('Accept'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        _respond(item, accept: false),
                                    child: const Text('Decline'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
