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
    this.connectionStateFor,
    this.changes,
    this.signalsProvider,
  });

  final List<NearbySignal> initialSignals;
  final Future<void> Function() onClearHistory;
  final Future<void> Function(NearbySignal signal)? onConnect;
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
        backgroundColor: NexoraColors.bgSurfaceElevated,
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
            style: TextButton.styleFrom(foregroundColor: NexoraColors.error),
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
        title: const Text('Recently Seen'),
        actions: [
          if (_signals.isNotEmpty)
            TextButton(onPressed: _confirmClear, child: const Text('Clear')),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search people you passed...',
              ),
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
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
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
                            padding: const EdgeInsets.only(left: 4, bottom: 4),
                            child: Text(
                              _formatDate(sig.seenAt),
                              style: const TextStyle(
                                color: NexoraColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          NearbyUserCard(
                            profile: profile,
                            connectionState: connState,
                            onConnect: canConnect
                                ? () => widget.onConnect!(sig)
                                : null,
                            onViewProfile: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => StreamBuilder<void>(
                                    stream: widget.changes,
                                    builder: (_, __) {
                                      final liveState =
                                          widget.connectionStateFor
                                                  ?.call(sig) ??
                                              connState;
                                      final liveCanConnect = widget.onConnect !=
                                              null &&
                                          (liveState ==
                                                  NearbyConnectionState.none ||
                                              liveState ==
                                                  NearbyConnectionState
                                                      .incoming);
                                      return PublicProfileScreen(
                                        profile: profile,
                                        connectionState: liveState,
                                        onConnect: liveCanConnect
                                            ? () => widget.onConnect!(sig)
                                            : null,
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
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
