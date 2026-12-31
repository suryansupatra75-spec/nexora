import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/widgets/micro_motion.dart';
import 'package:nexora/core/widgets/nexora_refresh.dart';

import '../../core/ble/ble_service.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import '../network/data/in_memory_network_repository.dart';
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
/// Accept / Decline actions and direct profile/chat access.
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
  final Set<String> _busyIds = {};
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

  void _showSnack(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(text), action: action));
  }

  Future<void> _respond(
    AppNotificationItem item, {
    required bool accept,
  }) async {
    final repo = widget.networkRepository;
    if (repo == null || item.memberId.isEmpty) return;
    if (_busyIds.contains(item.id)) return;
    final member = repo.memberById(item.memberId);
    if (member == null) return;
    setState(() => _busyIds.add(item.id));
    try {
      if (accept) {
        await repo.acceptRequest(member.id);
        if (mounted) celebrateConnection(context);
      } else {
        await repo.declineRequest(member.id);
      }
      await repo.markNotificationRead(item.id);
      String delivery = 'peer_not_live';
      final ble = widget.bleService;
      final me = widget.currentProfile;
      if (ble != null && me != null && member.ephemeralId.isNotEmpty) {
        delivery = await ble.sendPeerAction(
          targetEphemeralId: member.ephemeralId,
          type: accept ? 'acc' : 'dec',
          displayName: me.displayName,
          headline: accept ? me.headline : '',
          handle: accept ? me.effectiveHandle : '',
        );
      }
      final updated = repo.memberById(member.id) ?? member;
      if (accept) {
        final msg = delivery == 'delivered' || ble == null
            ? 'Connected with ${member.displayName}!'
            : 'Accepted locally. Peer was not notified nearby.';
        _showSnack(
          msg,
          action: widget.onOpenMember == null
              ? null
              : SnackBarAction(
                  label: 'View',
                  onPressed: () => widget.onOpenMember!(updated),
                ),
        );
      } else {
        _showSnack('Declined request from ${member.displayName}');
      }
    } on NetworkFailure catch (e) {
      _showSnack(e.message);
    } catch (_) {
      _showSnack('Could not update request right now.');
    } finally {
      if (mounted) setState(() => _busyIds.remove(item.id));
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
      body: NexoraRefresh(
        onRefresh: () async {
          if (repo is InMemoryNetworkRepository) await repo.hydrateRemote();
          if (mounted) setState(() {});
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 17, vertical: 13),
                decoration: BoxDecoration(
                  color: context.palette.accent,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: context.palette.borderSubtle),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      color: context.palette.textPrimary,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Your activity',
                        style: TextStyle(
                          fontFamily: 'NexoraPoster',
                          fontSize: 27,
                          fontWeight: FontWeight.w700,
                          color: context.palette.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${items.where((item) => !item.isRead).length} unread',
                      style: TextStyle(
                        color: context.palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: NexoraStateCard(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications yet',
                  message:
                      'Connection requests, messages, opportunity interests, and skill swaps will appear here.',
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final member = (repo != null && item.memberId.isNotEmpty)
                      ? repo.memberById(item.memberId)
                      : null;
                  final isReq =
                      item.category == NotificationCategory.connectionRequest;
                  final canRespond = isReq &&
                      member != null &&
                      member.status == ConnectionStatus.pending &&
                      member.isIncoming;
                  final isAccepted = member != null &&
                      member.status == ConnectionStatus.accepted;
                  final isDeclined = member != null &&
                      member.status == ConnectionStatus.rejected;
                  final busy = _busyIds.contains(item.id);

                  return Card(
                    color: item.isRead
                        ? context.palette.bgSurface
                        : context.palette.accent.withOpacity(.17),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: item.isRead
                            ? context.palette.borderSubtle
                            : context.palette.primary.withOpacity(0.5),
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
                              final canOpen = isReq ||
                                  item.category ==
                                      NotificationCategory.connectionAccepted ||
                                  item.category ==
                                      NotificationCategory.connectionDeclined ||
                                  item.category == NotificationCategory.message;
                              if (canOpen &&
                                  !(isReq && isDeclined) &&
                                  member != null &&
                                  widget.onOpenMember != null) {
                                widget.onOpenMember!(member);
                              }
                            },
                            leading: CircleAvatar(
                              backgroundColor: item.isRead
                                  ? context.palette.bgSurfaceElevated
                                  : context.palette.accent,
                              child: Icon(
                                _iconFor(item.category),
                                color: item.isRead
                                    ? context.palette.textMuted
                                    : context.palette.primary,
                              ),
                            ),
                            title: Text(
                              item.title,
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontWeight: item.isRead
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              item.body,
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            trailing: item.isRead
                                ? null
                                : Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: context.palette.primary,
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
                                      onPressed: busy
                                          ? null
                                          : () => _respond(item, accept: true),
                                      child: const Text('Accept'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: busy
                                          ? null
                                          : () => _respond(item, accept: false),
                                      child: const Text('Decline'),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (isAccepted &&
                              (isReq ||
                                  item.category ==
                                      NotificationCategory
                                          .connectionAccepted) &&
                              widget.onOpenMember != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 16,
                                    color: context.palette.success,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Connected',
                                    style: TextStyle(
                                      color: context.palette.success,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  OutlinedButton(
                                    onPressed: () =>
                                        widget.onOpenMember!(member),
                                    child: const Text('View Profile'),
                                  ),
                                ],
                              ),
                            )
                          else if (isReq && isDeclined)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Declined',
                                  style: TextStyle(
                                    color: context.palette.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
