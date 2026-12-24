import 'package:flutter/material.dart';

import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';

enum NotificationCategory {
  connectionRequest,
  connectionAccepted,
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
    this.isRead = false,
  });

  final String id;
  final NotificationCategory category;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      category: category,
      title: title,
      body: body,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
    );
  }
}

/// Screen 16 — Notifications Center.
/// Shows real empty state when no backend notifications exist (no fake items).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    this.initialNotifications = const [],
  });

  final List<AppNotificationItem> initialNotifications;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late List<AppNotificationItem> _items;

  @override
  void initState() {
    super.initState();
    _items = List<AppNotificationItem>.from(widget.initialNotifications);
  }

  void _markAllRead() {
    setState(() {
      _items = _items.map((n) => n.copyWith(isRead: true)).toList();
    });
  }

  void _markRead(int index) {
    final current = _items[index];
    if (current.isRead) return;
    setState(() {
      _items[index] = current.copyWith(isRead: true);
    });
  }

  IconData _iconFor(NotificationCategory category) {
    return switch (category) {
      NotificationCategory.connectionRequest => Icons.person_add_outlined,
      NotificationCategory.connectionAccepted => Icons.people_outline_rounded,
      NotificationCategory.message => Icons.chat_bubble_outline_rounded,
      NotificationCategory.opportunityInterest => Icons.explore_outlined,
      NotificationCategory.skillExchange => Icons.swap_horiz_rounded,
      NotificationCategory.account => Icons.shield_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items.any((n) => !n.isRead);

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
      body: _items.isEmpty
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
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = _items[index];
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: item.isRead
                          ? NexoraColors.borderSubtle
                          : NexoraColors.primary.withOpacity(0.5),
                    ),
                  ),
                  child: ListTile(
                    onTap: () => _markRead(index),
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
                        fontWeight:
                            item.isRead ? FontWeight.w500 : FontWeight.w700,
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
                );
              },
            ),
    );
  }
}
