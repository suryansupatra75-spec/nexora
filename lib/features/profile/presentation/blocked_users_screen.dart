import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/widgets/state_cards.dart';

/// Screen 21 — Blocked Users & Safety Center.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({
    super.key,
    this.initialBlockedIds = const {},
    this.blockedNames = const {},
    this.onUnblock,
  });

  final Set<String> initialBlockedIds;
  final Map<String, String> blockedNames;
  final Future<void> Function(String userId)? onUnblock;

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late final Set<String> _blockedIds;
  final Set<String> _unblockingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _blockedIds = Set<String>.from(widget.initialBlockedIds);
  }

  @override
  void didUpdateWidget(covariant BlockedUsersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialBlockedIds != widget.initialBlockedIds) {
      _blockedIds
        ..clear()
        ..addAll(widget.initialBlockedIds);
    }
  }

  String _labelFor(String id) {
    final raw = (widget.blockedNames[id] ?? '').trim();
    return raw.isNotEmpty ? raw : 'Blocked Member';
  }

  Future<void> _unblock(String id) async {
    if (_unblockingIds.contains(id)) return;
    setState(() => _unblockingIds.add(id));
    try {
      await widget.onUnblock?.call(id);
      if (!mounted) return;
      setState(() => _blockedIds.remove(id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User unblocked')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not unblock user. Try again.')),
      );
    } finally {
      if (mounted) {
        setState(() => _unblockingIds.remove(id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = _blockedIds.toList();
    ids.sort((a, b) {
      final left = _labelFor(a).toLowerCase();
      final right = _labelFor(b).toLowerCase();
      final cmp = left.compareTo(right);
      return cmp != 0 ? cmp : a.compareTo(b);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Blocked Users')),
      body: ids.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: NexoraStateCard(
                icon: Icons.shield_outlined,
                title: 'No blocked accounts',
                message:
                    'Anyone you block cannot send connection requests, message you, or see your profile.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: ids.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final id = ids[index];
                final rawName = (widget.blockedNames[id] ?? '').trim();
                final label = rawName.isNotEmpty ? rawName : 'Blocked Member';
                final busy = _unblockingIds.contains(id);
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: NexoraColors.secondarySoft,
                    child: Icon(
                      Icons.block_rounded,
                      color: NexoraColors.textSecondary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    label,
                    style: const TextStyle(
                      color: NexoraColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    rawName.isNotEmpty
                        ? 'Hidden from your network'
                        : 'Hidden from your network ($id)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: NexoraColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: busy ? null : () => _unblock(id),
                    child: busy
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Unblock'),
                  ),
                );
              },
            ),
    );
  }
}
