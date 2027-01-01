import 'offline_exchange.dart';
import '../../../core/storage/offline_profiles.dart';
import '../../../core/storage/offline_bundle.dart';
import 'package:flutter/material.dart';
import 'package:nexora/core/widgets/nexora_refresh.dart';

import '../../../core/config/supabase_config.dart';

import '../../../core/ble/ble_service.dart';
import '../../../core/theme/nexora_colors.dart';
import '../../messages/chat_screen.dart';
import '../../nearby/widgets/nearby_user_card.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_photo_view.dart';
import '../../profile/presentation/public_profile_screen.dart';
import '../domain/network_models.dart';
import 'connection_memory.dart';
import 'safety_sheet.dart';

/// Screen 15 — Connection Details.
/// Relationship actions execute through [NetworkRepository], never hardcoded.
class ConnectionDetailsScreen extends StatefulWidget {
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

  @override
  State<ConnectionDetailsScreen> createState() =>
      _ConnectionDetailsScreenState();
}

class _ConnectionDetailsScreenState extends State<ConnectionDetailsScreen> {
  ConnectionMember get member => widget.member;
  NetworkRepository get networkRepository => widget.networkRepository;
  String get currentUserId => widget.currentUserId;
  BleService? get bleService => widget.bleService;
  UserProfile? get currentProfile => widget.currentProfile;
  UserProfile? _details;
  bool _loading = false;
  DateTime? _saved;
  OfflineBundle? _direct;

  bool get _allowed =>
      networkRepository.memberById(member.id)?.status ==
          ConnectionStatus.accepted &&
      !networkRepository.blockedUserIds.contains(member.id);
  Future<void> _readDirect() async {
    if (!_allowed) return;
    final card = await OfflineBundle.load(currentUserId, member.id);
    if (mounted && _allowed && _details?.isPublic != false) {
      setState(() => _direct = card);
    }
  }

  Widget _received(OfflineBundle card) {
    final p = card.profile;
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.offline_pin_outlined),
        title: const Text('Saved Bluetooth card'),
        subtitle: Text('${p.displayName} · ${card.photos.length} photo posts'),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          const Text(
            'Shared directly by a paired device. Account details are self-reported.',
          ),
          if (p.headline.isNotEmpty) Text(p.headline),
          if (p.bio.isNotEmpty) Text(p.bio),
          if (card.photos.isNotEmpty)
            SizedBox(
              height: 145,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final photo in card.photos)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: InkWell(
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => Dialog(
                            child: InteractiveViewer(
                              child: Image.memory(photo),
                            ),
                          ),
                        ),
                        child: Image.memory(
                          photo,
                          width: 135,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ProfilePortfolio(profile: p),
          TextButton(
            onPressed: () async {
              await OfflineVault.purge(
                '${OfflineVault.prefix(currentUserId, member.id)}direct',
              );
              if (mounted) setState(() => _direct = null);
            },
            child: const Text('Remove saved card'),
          ),
        ],
      ),
    );
  }

  UserProfile _preview(ConnectionMember m) => UserProfile(
        id: m.id,
        displayName: m.displayName,
        headline: m.headline,
        avatarUrl: m.avatarUrl,
        bio: m.bio,
        handle: m.handle,
        skills: m.skills,
        interests: m.interests,
      );

  @override
  void initState() {
    super.initState();
    _readDirect();
    _refresh();
  }

  Future<void> _refresh() async {
    final live = networkRepository.memberById(member.id) ?? member;
    if (_loading ||
        !SupabaseConfig.isInitialized ||
        live.status != ConnectionStatus.accepted ||
        networkRepository.blockedUserIds.contains(live.id)) return;
    final shelf = OfflineProfiles(currentUserId, live.id);
    if (!shelf.valid || !_allowed) return;
    setState(() => _loading = true);
    try {
      await shelf.load(_preview(live), (p, saved, _) {
        if (!mounted || !_allowed) return;
        setState(() {
          _details = p;
          _saved = saved;
          if (!p.isPublic) _direct = null;
        });
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openSafety(
    BuildContext context,
    ConnectionMember liveMember,
  ) async {
    final blocked = await showSafetyActionSheet(
      context: context,
      member: liveMember,
      repository: networkRepository,
    );
    if (blocked && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<void>(
      stream: networkRepository.changes,
      builder: (context, _) {
        final live = networkRepository.memberById(member.id) ?? member;
        final visible = _allowed &&
            live.status == ConnectionStatus.accepted &&
            !networkRepository.blockedUserIds.contains(live.id);
        final shared = visible ? _details ?? _preview(live) : null;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Connection'),
            actions: [
              IconButton(
                tooltip: 'Safety options',
                onPressed: () => _openSafety(context, live),
                icon: const Icon(Icons.more_vert_rounded),
              ),
            ],
          ),
          body: NexoraRefresh(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          height: 8,
                          decoration: BoxDecoration(
                            color: context.palette.accent,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ProfileAvatar(
                          name: live.displayName,
                          source: shared?.avatarUrl ?? live.avatarUrl,
                          size: 72,
                          fontSize: 26,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          shared?.displayName ?? live.displayName,
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontFamily: 'NexoraEditorial',
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (live.headline.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            live.headline,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        if (live.sharedInterest.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Chip(label: Text('Shared: ${live.sharedInterest}')),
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
                                        member: live,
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
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => StreamBuilder<void>(
                                        stream: networkRepository.changes,
                                        builder: (ctx, _) {
                                          if (!_allowed) {
                                            return const Scaffold(
                                              body: Center(
                                                child: Text(
                                                  'Connection unavailable',
                                                ),
                                              ),
                                            );
                                          }
                                          final current = networkRepository
                                                  .memberById(member.id) ??
                                              live;
                                          final profile =
                                              shared ?? _preview(current);
                                          return PublicProfileScreen(
                                            profile: profile,
                                            connectionState:
                                                NearbyConnectionState.connected,
                                            onMessage: () {
                                              Navigator.of(ctx).pushReplacement(
                                                MaterialPageRoute<void>(
                                                  builder: (_) => ChatScreen(
                                                    member: current,
                                                    currentUserId:
                                                        currentUserId,
                                                    networkRepository:
                                                        networkRepository,
                                                    bleService: bleService,
                                                    currentProfile:
                                                        currentProfile,
                                                  ),
                                                ),
                                              );
                                            },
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
                if (_loading) const LinearProgressIndicator(),
                if (visible && _saved != null)
                  Text(
                    'Saved offline · ${MaterialLocalizations.of(context).formatShortDate(_saved!)}',
                  ),
                if (visible &&
                    currentProfile != null &&
                    currentProfile!.id == currentUserId)
                  OfflineExchange(
                    me: currentProfile!,
                    peer: live,
                    repository: networkRepository,
                    onSaved: _readDirect,
                  ),
                if (visible && _direct != null) _received(_direct!),
                if (visible)
                  ConnectionMemoryCard(
                    accountId: currentUserId,
                    peerId: live.id,
                  ),
                if (shared != null) ProfilePortfolio(profile: shared),
                const SizedBox(height: 16),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: context.palette.error.withOpacity(0.4),
                    ),
                  ),
                  child: ListTile(
                    leading: Icon(
                      Icons.block_rounded,
                      color: context.palette.error,
                    ),
                    title: Text(
                      'Block or Report',
                      style: TextStyle(color: context.palette.error),
                    ),
                    onTap: () => _openSafety(context, live),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
