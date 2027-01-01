import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ble/ble_models.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/state_cards.dart';
import '../profile/domain/user_profile.dart';
import '../profile/presentation/public_profile_screen.dart';
import 'widgets/nearby_user_card.dart';

/// Screen 19 — Discovery History ("People You Met").
/// Shows locally cached nearby encounters with timestamps and clear control.
class DiscoveryHistoryScreen extends StatefulWidget {
  const DiscoveryHistoryScreen({
    super.key,
    required this.initialSignals,
    required this.onClearHistory,
    this.onConnect,
    this.onDecline,
    this.connectionStateFor,
    this.changes,
    this.signalsProvider,
  });

  final List<NearbySignal> initialSignals;
  final Future<void> Function() onClearHistory;
  final Future<void> Function(NearbySignal signal)? onConnect;
  final Future<void> Function(NearbySignal signal)? onDecline;
  final NearbyConnectionState Function(NearbySignal signal)? connectionStateFor;
  final Stream<void>? changes;
  final List<NearbySignal> Function()? signalsProvider;

  @override
  State<DiscoveryHistoryScreen> createState() => _DiscoveryHistoryScreenState();
}

class _DiscoveryHistoryScreenState extends State<DiscoveryHistoryScreen> {
  final _searchCtrl = TextEditingController();
  late List<NearbySignal> _signals;
  StreamSubscription<void>? _changesSub;

  @override
  void initState() {
    super.initState();
    _signals = List<NearbySignal>.from(widget.initialSignals)
      ..sort((a, b) => b.seenAt.compareTo(a.seenAt));
    _changesSub = widget.changes?.listen((_) {
      if (!mounted) return;
      final provider = widget.signalsProvider;
      if (provider == null) return;
      final updated = List<NearbySignal>.from(provider())
        ..sort((a, b) => b.seenAt.compareTo(a.seenAt));
      setState(() => _signals = updated);
    });
  }

  @override
  void dispose() {
    _changesSub?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openProfile(
    NearbySignal sig,
    UserProfile profile,
    NearbyConnectionState fallbackState,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StreamBuilder<void>(
          stream: widget.changes,
          builder: (_, __) {
            final state = widget.connectionStateFor?.call(sig) ?? fallbackState;
            final isOpen = state == NearbyConnectionState.none ||
                state == NearbyConnectionState.incoming;
            return PublicProfileScreen(
              profile: profile,
              connectionState: state,
              onConnect: widget.onConnect != null && isOpen
                  ? () => widget.onConnect!(sig)
                  : null,
            );
          },
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final l = dt.toLocal();
    final d = l.day.toString().padLeft(2, '0');
    final m = l.month.toString().padLeft(2, '0');
    final h = l.hour.toString().padLeft(2, '0');
    final min = l.minute.toString().padLeft(2, '0');
    return '$d/$m · $h:$min';
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.palette.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: context.palette.primary, width: 1.2),
        ),
        title: const Text('Clear discovery history?'),
        content: const Text(
          'Removes all locally saved nearby encounter timestamps from this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.palette.error),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.onClearHistory();
    if (mounted) setState(() => _signals.clear());
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final visible = _signals.where((s) {
      if (!s.hasPreview) return false;
      if (q.isEmpty) return true;
      return s.displayName.toLowerCase().contains(q) ||
          s.headline.toLowerCase().contains(q) ||
          s.skills.any((sk) => sk.toLowerCase().contains(q));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Recently Seen',
          style: TextStyle(
            fontFamily: 'NexoraPoster',
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: context.palette.primary,
          ),
        ),
        actions: [
          if (_signals.isNotEmpty)
            TextButton(
              onPressed: _confirmClear,
              style: TextButton.styleFrom(
                foregroundColor: context.palette.primary,
              ),
              child: const Text('Clear'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: context.palette.primary,
                ),
                hintText: 'Search people you passed...',
                filled: true,
                fillColor: context.palette.bgSurface,
                enabledBorder: OutlineInputBorder(
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  borderSide: BorderSide(
                    color: context.palette.primary,
                    width: 1.1,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  borderSide: BorderSide(
                    color: context.palette.primary,
                    width: 1.7,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  color: context.palette.primary,
                  size: 15,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Encounter timestamps are saved on this phone.',
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: visible.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: NexoraStateCard(
                      icon: Icons.history_rounded,
                      title: 'No discovery history yet',
                      message:
                          'People you discover nearby will appear here with timestamps saved only on this phone.',
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 18),
                    itemBuilder: (context, index) {
                      final sig = visible[index];
                      final normName = sig.displayName
                          .trim()
                          .toLowerCase()
                          .replaceAll(' ', '_');
                      final stableId = 'peer_$normName';
                      final profile = UserProfile(
                        id: stableId,
                        displayName: sig.displayName,
                        headline: sig.headline,
                        roleLabel: sig.roleLabel,
                        bio: sig.bio,
                        handle: sig.handle,
                        avatarUrl:
                            sig.avatarPath.isNotEmpty ? sig.avatarPath : null,
                        skills: sig.skills,
                        interests: sig.interests,
                      );
                      final connState = widget.connectionStateFor?.call(sig) ??
                          NearbyConnectionState.none;
                      final canConnect = widget.onConnect != null &&
                          (connState == NearbyConnectionState.none ||
                              connState == NearbyConnectionState.incoming);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.palette.accent,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: context.palette.primary,
                                    ),
                                  ),
                                  child: Text(
                                    _formatDate(sig.seenAt),
                                    style: TextStyle(
                                      color: context.palette.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Divider(
                                    color: context.palette.primary
                                        .withOpacity(0.3),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          NearbyUserCard(
                            profile: profile,
                            connectionState: connState,
                            onConnect: canConnect
                                ? () => widget.onConnect!(sig)
                                : null,
                            onDecline: widget.onDecline != null &&
                                    connState == NearbyConnectionState.incoming
                                ? () => widget.onDecline!(sig)
                                : null,
                            onViewProfile: () =>
                                _openProfile(sig, profile, connState),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
