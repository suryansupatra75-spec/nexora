import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/ble/ble_models.dart';
import '../../core/ble/ble_service.dart';
import '../../core/config/app_config.dart';
import '../../core/config/supabase_config.dart';
import '../../core/storage/local_store.dart';
import '../../core/supabase/supabase_ble_token_service.dart';
import '../../core/supabase/supabase_profile_sync.dart';
import '../../core/theme/nexora_colors.dart';
import '../../core/widgets/nexora_logo.dart';
import '../../core/widgets/state_cards.dart';
import '../explore/domain/explore_models.dart';
import '../messages/chat_screen.dart';
import '../network/data/in_memory_network_repository.dart';
import '../network/domain/network_models.dart';
import '../network/presentation/connection_details_screen.dart';
import '../network/presentation/safety_sheet.dart';
import '../notifications/notifications_screen.dart';
import '../profile/domain/user_profile.dart';
import '../profile/presentation/public_profile_screen.dart';
import 'discovery_history_screen.dart';
import 'widgets/living_radar_orbs.dart';
import 'widgets/nearby_user_card.dart';

/// Optional backend resolver that turns rotating BLE tokens into public profiles.
/// Wire to Supabase `ble-ephemeral-token` (`action: "resolve"`) once configured.
typedef NearbyProfileResolver = Future<List<UserProfile>> Function(
  List<String> tokens,
);

/// Tab 1: Living Network (Nearby Radar).
/// Discovery starts OFF by default per Rule 8.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({
    super.key,
    required this.bleService,
    this.localStore,
    this.currentProfile,
    this.networkRepository,
    this.exploreRepository,
    this.profileResolver,
    this.onDiscoveryStateChanged,
    this.isTabVisible = true,
  });

  final BleService bleService;
  final LocalStore? localStore;
  final UserProfile? currentProfile;
  final NetworkRepository? networkRepository;
  final ExploreRepository? exploreRepository;
  final NearbyProfileResolver? profileResolver;
  final ValueChanged<bool>? onDiscoveryStateChanged;
  final bool isTabVisible;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen> {
  static const List<String> _filters = [
    'All',
    'Developers',
    'Founders',
    'Designers',
    'Mentors',
  ];

  DiscoveryState _state = DiscoveryState.idle;
  String _selectedFilter = _filters.first;
  bool _busy = false;
  String? _error;

  final Map<String, NearbySignal> _signalsByToken = {};
  final Set<String> _liveTokens = {};
  final Map<String, UserProfile> _resolvedById = {};
  final Map<String, UserProfile> _remotePeerCache = {};
  final Set<String> _fetchingPeerKeys = {};
  final _historyChangesController = StreamController<void>.broadcast();
  bool _resolving = false;
  String? _resolveMessage;
  StreamSubscription<NearbySignal>? _signalSubscription;
  StreamSubscription<void>? _networkSub;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _loadCachedSignals();
    _networkSub = widget.networkRepository?.changes.listen((_) {
      _syncSkillPeers();
      if (mounted) setState(() {});
    });
    _signalSubscription = widget.bleService.nearbySignals.listen(
      (signal) {
        if (!mounted || signal.ephemeralId.isEmpty) return;
        final existing = _signalsByToken[signal.ephemeralId];
        final merged = existing == null ? signal : existing.mergeWith(signal);
        final isNew = existing == null;
        final changed =
            existing != null && merged.isRicherOrUpdatedComparedTo(existing);
        _signalsByToken[signal.ephemeralId] = merged;
        final addedLive = _liveTokens.add(signal.ephemeralId);
        if (isNew || changed || addedLive) {
          setState(() {});
        }
        if (isNew || changed) {
          if (!_historyChangesController.isClosed) {
            _historyChangesController.add(null);
          }
          _schedulePersistSignals();
          if (merged.hasPreview) {
            _hydratePeerFromSupabase(merged);
            final repo = widget.networkRepository;
            if (repo is InMemoryNetworkRepository) {
              repo.syncMemberPreview(
                displayName: merged.displayName,
                ephemeralId: merged.ephemeralId,
                headline: merged.headline,
                bio: merged.bio,
                handle: merged.handle,
                avatarUrl:
                    merged.avatarPath.isNotEmpty ? merged.avatarPath : null,
                skills: merged.skills,
                interests: merged.interests,
              );
            } else {
              repo?.updateMemberEphemeralId(
                merged.displayName,
                merged.ephemeralId,
              );
            }
            _syncSkillPeers();
          } else {
            _resolveNearbyProfiles();
          }
        }
      },
      onError: (_) {
        // Ignore transient platform stream errors; status banner handles state.
      },
    );
  }

  Future<void> _loadCachedSignals() async {
    final store = widget.localStore;
    if (store == null) return;
    final json = await store.readJson('nearby_cache');
    final rawList = json?['signals'];
    if (rawList is! List || !mounted) return;
    var loaded = false;
    for (final item in rawList) {
      if (item is Map) {
        final sig = NearbySignal.fromMap(item);
        if (sig.ephemeralId.isNotEmpty) {
          _signalsByToken[sig.ephemeralId] = sig;
          loaded = true;
        }
      }
    }
    if (loaded && mounted) {
      setState(() {});
      _syncSkillPeers();
    }
  }

  void _syncSkillPeers() {
    final explore = widget.exploreRepository;
    if (explore == null) return;
    final blocked = widget.networkRepository?.blockedUserIds ?? const {};
    final peers = _dedupeByPerson(_signalsByToken.values.toList())
        .map(_profileFromSignal)
        .where((p) => !blocked.contains(p.id))
        .map(
          (p) => SkillExchangeProfile(
            userId: p.id,
            displayName: p.displayName,
            headline: p.headline,
            canTeach: p.skills,
            wantToLearn: p.interests,
          ),
        )
        .toList();
    explore.syncPeerProfiles(peers);
  }

  Timer? _cacheWriteTimer;

  void _schedulePersistSignals() {
    _cacheWriteTimer?.cancel();
    _cacheWriteTimer = Timer(
      const Duration(milliseconds: 800),
      () => _persistSignals(),
    );
  }

  Future<void> _persistSignals() async {
    final store = widget.localStore;
    if (store == null) return;
    final sorted = _signalsByToken.values.toList()
      ..sort((a, b) => b.seenAt.compareTo(a.seenAt));
    final list = sorted.take(30).map((s) => s.toJson()).toList();
    await store.writeJson('nearby_cache', {'signals': list});
  }

  String _formatSeenDate(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final mo = local.month.toString().padLeft(2, '0');
    final da = local.day.toString().padLeft(2, '0');
    return 'Seen $da/$mo $hh:$mm · Nearby';
  }

  Future<void> _resolveNearbyProfiles() async {
    final resolver = widget.profileResolver;
    if (resolver == null) {
      if (!AppConfig.hasSupabaseConfig && mounted) {
        setState(() {
          _resolving = false;
          _resolveMessage =
              'Backend not connected yet. Configure Supabase to load profiles.';
        });
      }
      return;
    }
    if (_resolving || _signalsByToken.isEmpty) return;
    setState(() {
      _resolving = true;
      _resolveMessage = null;
    });
    try {
      final profiles = await resolver(_signalsByToken.keys.toList());
      if (!mounted) return;
      setState(() {
        for (final p in profiles) {
          _resolvedById[p.id] = p;
        }
        _resolveMessage = profiles.isEmpty
            ? 'Waiting for verified nearby profiles to appear.'
            : null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _resolveMessage = 'Could not load nearby profiles. Tap retry.';
        });
      }
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  @override
  void dispose() {
    _cacheWriteTimer?.cancel();
    _signalSubscription?.cancel();
    _networkSub?.cancel();
    _historyChangesController.close();
    super.dispose();
  }

  NearbyConnectionState _connectionStateFor(String memberId) {
    final repo = widget.networkRepository;
    if (repo == null) return NearbyConnectionState.none;
    final member = repo.memberById(memberId);
    if (member == null) return NearbyConnectionState.none;
    return switch (member.status) {
      ConnectionStatus.accepted => NearbyConnectionState.connected,
      ConnectionStatus.pending => member.isIncoming
          ? NearbyConnectionState.incoming
          : NearbyConnectionState.pending,
      _ => NearbyConnectionState.none,
    };
  }

  Future<void> _sendConnect(
    UserProfile profile,
    List<String> shared, {
    String ephemeralId = '',
  }) async {
    final repo = widget.networkRepository;
    if (repo == null) return;
    final me = widget.currentProfile;
    try {
      final before = repo.statusForMember(profile.id);
      await repo.sendConnectionRequest(
        ConnectionMember(
          id: profile.id,
          displayName: profile.displayName,
          headline: profile.headline,
          bio: profile.bio,
          handle: profile.handle,
          skills: profile.skills,
          interests: profile.interests,
          sharedInterest: shared.isNotEmpty ? shared.first : '',
          avatarUrl: profile.avatarUrl,
          ephemeralId: ephemeralId,
          status: ConnectionStatus.pending,
          isIncoming: false,
        ),
      );
      final after = repo.statusForMember(profile.id);
      final actionType = before == ConnectionStatus.pending &&
              after == ConnectionStatus.accepted
          ? 'acc'
          : 'req';
      var delivery = 'peer_not_live';
      if (ephemeralId.isNotEmpty && me != null) {
        delivery = await widget.bleService.sendPeerAction(
          targetEphemeralId: ephemeralId,
          type: actionType,
          displayName: me.displayName,
          headline: me.headline,
          handle: me.effectiveHandle,
        );
      }
      if (mounted) {
        final updated = repo.memberById(profile.id);
        final msg = after == ConnectionStatus.accepted
            ? (delivery == 'delivered'
                ? 'Connected with ${profile.displayName}!'
                : 'Connected locally. Peer was not notified nearby.')
            : switch (delivery) {
                'delivered' => 'Request delivered to ${profile.displayName}',
                'peer_outdated' =>
                  'Peer needs latest APK to receive live requests',
                'peer_not_live' => 'Saved locally — peer not live in range yet',
                _ => 'Saved locally — Bluetooth delivery failed, retry closer',
              };
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(msg),
            action: (after == ConnectionStatus.accepted && updated != null)
                ? SnackBarAction(
                    label: 'View',
                    onPressed: () {
                      if (!mounted) return;
                      final live = repo.memberById(profile.id);
                      if (live == null ||
                          live.status != ConnectionStatus.accepted) {
                        return;
                      }
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ConnectionDetailsScreen(
                            member: live,
                            currentUserId: me?.id ?? '',
                            networkRepository: repo,
                            bleService: widget.bleService,
                            currentProfile: me,
                          ),
                        ),
                      );
                    },
                  )
                : null,
          ),
        );
      }
    } on NetworkFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Future<void> _sendDecline(
    UserProfile profile, {
    String ephemeralId = '',
  }) async {
    final repo = widget.networkRepository;
    if (repo == null) return;
    final me = widget.currentProfile;
    try {
      await repo.declineRequest(profile.id);
      if (ephemeralId.isNotEmpty && me != null) {
        await widget.bleService.sendPeerAction(
          targetEphemeralId: ephemeralId,
          type: 'dec',
          displayName: me.displayName,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Declined request from ${profile.displayName}'),
          ),
        );
      }
    } on NetworkFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  List<String> _sharedInterestsFor(UserProfile peer) {
    final mine = widget.currentProfile?.interests ?? const [];
    if (mine.isEmpty || peer.interests.isEmpty) return const [];
    final mineLower = mine.map((e) => e.trim().toLowerCase()).toSet();
    return peer.interests
        .where((i) => mineLower.contains(i.trim().toLowerCase()))
        .toList();
  }

  List<NearbySignal> _dedupeByPerson(List<NearbySignal> raw) {
    final byPerson = <String, NearbySignal>{};
    for (final sig in raw) {
      if (!sig.hasPreview) continue;
      final key = sig.displayName.trim().toLowerCase();
      final existing = byPerson[key];
      if (existing == null) {
        byPerson[key] = sig;
      } else {
        // Always let the newer signal win non-empty fields while keeping any
        // richer fields (bio/skills/avatarPath) from the older token.
        final isSigNewer = sig.seenAt.isAfter(existing.seenAt);
        final older = isSigNewer ? existing : sig;
        final newer = isSigNewer ? sig : existing;
        final merged = older.mergeWith(newer);
        byPerson[key] = NearbySignal(
          ephemeralId: newer.ephemeralId,
          seenAt: merged.seenAt,
          approxBand: merged.approxBand,
          displayName: merged.displayName,
          headline: merged.headline,
          bio: merged.bio,
          roleLabel: merged.roleLabel,
          statusLabel: merged.statusLabel,
          availabilityTag: merged.availabilityTag,
          handle: merged.handle,
          avatarPath: merged.avatarPath,
          skills: merged.skills,
          interests: merged.interests,
        );
      }
    }
    return byPerson.values.toList()
      ..sort((a, b) => b.seenAt.compareTo(a.seenAt));
  }

  bool _matchesFilter(UserProfile profile) {
    if (_selectedFilter == 'All') return true;
    final haystack = [
      profile.headline,
      profile.roleLabel,
      profile.statusLabel,
      profile.bio,
      ...profile.skills,
      ...profile.interests,
    ].join(' ').toLowerCase();
    return switch (_selectedFilter) {
      'Developers' => haystack.contains('dev') ||
          haystack.contains('eng') ||
          haystack.contains('flutter') ||
          haystack.contains('python') ||
          haystack.contains('code'),
      'Founders' => haystack.contains('founder') ||
          haystack.contains('startup') ||
          haystack.contains('ceo') ||
          haystack.contains('build'),
      'Designers' => haystack.contains('design') ||
          haystack.contains('ui') ||
          haystack.contains('ux') ||
          haystack.contains('figma'),
      'Mentors' => haystack.contains('mentor') ||
          haystack.contains('coach') ||
          haystack.contains('lead') ||
          haystack.contains('teach'),
      _ => true,
    };
  }

  Future<void> _hydratePeerFromSupabase(NearbySignal sig) async {
    if (!SupabaseConfig.isInitialized) return;
    final key = sig.displayName.trim().toLowerCase();
    if (key.isEmpty ||
        _remotePeerCache.containsKey(key) ||
        _fetchingPeerKeys.contains(key)) {
      return;
    }
    _fetchingPeerKeys.add(key);
    try {
      final sync = SupabaseProfileSync(client: Supabase.instance.client);
      final remote = await sync.fetchPeerProfile(
        fallback: _profileFromSignal(sig),
      );
      if (remote == null || !mounted) return;
      _remotePeerCache[key] = remote;
      setState(() {});
      final repo = widget.networkRepository;
      if (repo is InMemoryNetworkRepository) {
        repo.syncMemberPreview(
          displayName: remote.displayName,
          ephemeralId: sig.ephemeralId,
          headline: remote.headline,
          bio: remote.bio,
          handle: remote.handle,
          avatarUrl: remote.avatarUrl,
          skills: remote.skills,
          interests: remote.interests,
        );
      }
    } finally {
      _fetchingPeerKeys.remove(key);
    }
  }

  NearbySignal _withRemoteAvatar(NearbySignal s) {
    final key = s.displayName.trim().toLowerCase();
    final remoteUrl = _remotePeerCache[key]?.avatarUrl;
    if (remoteUrl != null && remoteUrl.toLowerCase().startsWith('https://')) {
      return s.mergeWith(
        NearbySignal(
          ephemeralId: s.ephemeralId,
          seenAt: s.seenAt,
          avatarPath: remoteUrl,
        ),
      );
    }
    return s;
  }

  UserProfile _profileFromSignal(NearbySignal sig) {
    final name = sig.displayName.trim();
    final stableId = 'peer_${name.toLowerCase().replaceAll(' ', '_')}';
    final remote = _remotePeerCache[name.toLowerCase()];
    final localAvatar = sig.avatarPath.isNotEmpty ? sig.avatarPath : null;
    final remoteAvatar = remote?.avatarUrl;
    final hasRemoteHttps = remoteAvatar != null &&
        remoteAvatar.toLowerCase().startsWith('https://');
    final resolvedAvatar = hasRemoteHttps ? remoteAvatar : localAvatar;
    final fallbackHeadline = remote?.headline ?? '';
    final fallbackBio = remote?.bio ?? '';
    final fallbackRole = remote?.roleLabel ?? '';
    final fallbackStatus = remote?.statusLabel ?? '';
    final fallbackAvail = remote?.availabilityTag ?? '';
    final fallbackHandle = remote?.handle ?? '';
    final fallbackSkills = remote?.skills ?? const <String>[];
    final fallbackInterests = remote?.interests ?? const <String>[];
    return UserProfile(
      id: stableId,
      displayName: sig.displayName,
      headline: sig.headline.isNotEmpty ? sig.headline : fallbackHeadline,
      bio: sig.bio.isNotEmpty ? sig.bio : fallbackBio,
      avatarUrl: resolvedAvatar,
      coverUrl: remote?.coverUrl,
      roleLabel: sig.roleLabel.isNotEmpty ? sig.roleLabel : fallbackRole,
      statusLabel:
          sig.statusLabel.isNotEmpty ? sig.statusLabel : fallbackStatus,
      availabilityTag:
          sig.availabilityTag.isNotEmpty ? sig.availabilityTag : fallbackAvail,
      handle: sig.handle.isNotEmpty ? sig.handle : fallbackHandle,
      skills: sig.skills.isNotEmpty ? sig.skills : fallbackSkills,
      interests: sig.interests.isNotEmpty ? sig.interests : fallbackInterests,
    );
  }

  void _openPublicProfile(
    UserProfile profile,
    List<String> shared, {
    String ephemeralId = '',
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StreamBuilder<void>(
          stream: widget.networkRepository?.changes,
          builder: (builderContext, __) {
            final connState = _connectionStateFor(profile.id);
            return PublicProfileScreen(
              profile: profile,
              connectionState: connState,
              onConnect: (connState == NearbyConnectionState.none ||
                          connState == NearbyConnectionState.incoming) &&
                      widget.networkRepository != null
                  ? () => _sendConnect(
                        profile,
                        shared,
                        ephemeralId: ephemeralId,
                      )
                  : null,
              onDecline: connState == NearbyConnectionState.incoming &&
                      widget.networkRepository != null
                  ? () => _sendDecline(profile, ephemeralId: ephemeralId)
                  : null,
              onMessage: connState == NearbyConnectionState.connected &&
                      widget.networkRepository != null
                  ? () {
                      final member =
                          widget.networkRepository!.memberById(profile.id);
                      if (member == null ||
                          member.status != ConnectionStatus.accepted) {
                        ScaffoldMessenger.of(builderContext).showSnackBar(
                          const SnackBar(
                            content: Text('Connection is no longer active.'),
                          ),
                        );
                        return;
                      }
                      Navigator.of(builderContext).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ChatScreen(
                            member: member,
                            currentUserId: widget.currentProfile?.id ?? '',
                            networkRepository: widget.networkRepository!,
                            bleService: widget.bleService,
                            currentProfile: widget.currentProfile,
                          ),
                        ),
                      );
                    }
                  : null,
              onSafetyMenu: widget.networkRepository == null
                  ? null
                  : () async {
                      final blocked = await showSafetyActionSheet(
                        context: builderContext,
                        member: ConnectionMember(
                          id: profile.id,
                          displayName: profile.displayName,
                          headline: profile.headline,
                        ),
                        repository: widget.networkRepository!,
                      );
                      if (blocked && builderContext.mounted) {
                        Navigator.of(builderContext).pop();
                      }
                    },
            );
          },
        ),
      ),
    );
  }

  Widget _buildPreviewList(List<NearbySignal> signals) {
    final blocked = widget.networkRepository?.blockedUserIds ?? const {};
    final deduped = _dedupeByPerson(signals)
        .map((s) => (sig: s, profile: _profileFromSignal(s)))
        .where((entry) => !blocked.contains(entry.profile.id))
        .where((entry) => _matchesFilter(entry.profile))
        .toList();
    if (deduped.isEmpty) {
      return NexoraStateCard(
        icon: Icons.filter_list_rounded,
        title: 'No matches for $_selectedFilter',
        message: 'Try switching to All to see everyone detected nearby.',
        actionLabel: 'Show All',
        onAction: () => setState(() => _selectedFilter = 'All'),
      );
    }
    return Column(
      children: deduped.map((entry) {
        final sig = entry.sig;
        final profile = entry.profile;
        final shared = _sharedInterestsFor(profile);
        final connState = _connectionStateFor(profile.id);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: NearbyUserCard(
            profile: profile,
            sharedInterests: shared,
            connectionState: connState,
            seenLabel: _formatSeenDate(sig.seenAt),
            onViewProfile: () => _openPublicProfile(
              profile,
              shared,
              ephemeralId: sig.ephemeralId,
            ),
            onConnect: (connState == NearbyConnectionState.none ||
                        connState == NearbyConnectionState.incoming) &&
                    widget.networkRepository != null
                ? () => _sendConnect(
                      profile,
                      shared,
                      ephemeralId: sig.ephemeralId,
                    )
                : null,
            onDecline: connState == NearbyConnectionState.incoming &&
                    widget.networkRepository != null
                ? () => _sendDecline(profile, ephemeralId: sig.ephemeralId)
                : null,
          ),
        );
      }).toList(),
    );
  }

  Future<void> _loadStatus() async {
    try {
      final status = await widget.bleService.getStatus();
      if (mounted) {
        setState(() {
          _state = status;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _state = DiscoveryState.idle;
        });
      }
    }
  }

  Future<void> _toggleDiscovery() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final isPublic = widget.currentProfile?.isPublic ?? true;
      final preview = isPublic
          ? widget.currentProfile?.toBlePreview()
          : const <String, Object?>{};
      final avatar = isPublic ? widget.currentProfile?.avatarUrl : null;
      DiscoveryState next;
      if (_state == DiscoveryState.active) {
        next = await widget.bleService.pauseDiscovery();
        _liveTokens.clear();
      } else {
        final token = SupabaseConfig.isInitialized
            ? (await SupabaseBleTokenService(client: Supabase.instance.client)
                    .issueEphemeralId() ??
                generateRotatingHexToken())
            : generateRotatingHexToken();
        next = await widget.bleService.startDiscovery(
          ephemeralId: token,
          publicPreview: preview,
        );
        if (next == DiscoveryState.active) {
          _liveTokens.clear();
        }
      }
      if (next == DiscoveryState.active) {
        await widget.bleService.updateLocalAvatar(avatar);
      }
      if (mounted) {
        setState(() => _state = next);
        widget.onDiscoveryStateChanged?.call(next == DiscoveryState.active);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to update discovery state right now.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopDiscovery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      _cacheWriteTimer?.cancel();
      final next = await widget.bleService.stopDiscovery();
      if (mounted) {
        setState(() {
          _state = next;
          _signalsByToken.clear();
          _liveTokens.clear();
          _resolvedById.clear();
          _resolveMessage = null;
        });
        widget.onDiscoveryStateChanged?.call(false);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = _state == DiscoveryState.active;
    final statusColor = switch (_state) {
      DiscoveryState.active => NexoraColors.success,
      DiscoveryState.paused => NexoraColors.warning,
      DiscoveryState.permissionDenied ||
      DiscoveryState.bluetoothOff =>
        NexoraColors.warning,
      _ => NexoraColors.textMuted,
    };
    final statusLabel = switch (_state) {
      DiscoveryState.active => 'Discovery Active · BLE Nearby',
      DiscoveryState.paused => 'Discovery Paused',
      DiscoveryState.unsupported => 'BLE Unavailable',
      DiscoveryState.permissionDenied => 'Permission Required',
      DiscoveryState.bluetoothOff => 'Bluetooth is Off',
      DiscoveryState.idle => 'Discovery Off (Default)',
    };

    final signals = _signalsByToken.values.toList()
      ..sort((a, b) => b.seenAt.compareTo(a.seenAt));
    final blockedIds = widget.networkRepository?.blockedUserIds ?? const {};
    String peerIdOf(NearbySignal s) {
      final slug = s.displayName.trim().toLowerCase().replaceAll(' ', '_');
      return 'peer_$slug';
    }

    final liveSignals = isActive
        ? signals
            .where((s) => _liveTokens.contains(s.ephemeralId))
            .toList(growable: false)
        : const <NearbySignal>[];
    final radarSignals = <NearbySignal>[
      for (final s in _dedupeByPerson(liveSignals))
        if (!blockedIds.contains(peerIdOf(s))) _withRemoteAvatar(s),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            NexoraLogo(size: 26),
            SizedBox(width: 10),
            Text(
              'NEXORA',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                fontSize: 18,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Recently seen',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DiscoveryHistoryScreen(
                    initialSignals: _signalsByToken.values.toList(),
                    changes: _historyChangesController.stream,
                    signalsProvider: () => _signalsByToken.values.toList(),
                    connectionStateFor: (sig) {
                      final p = _profileFromSignal(sig);
                      return _connectionStateFor(p.id);
                    },
                    onConnect: widget.networkRepository == null
                        ? null
                        : (sig) {
                            final p = _profileFromSignal(sig);
                            final shared = _sharedInterestsFor(p);
                            return _sendConnect(
                              p,
                              shared,
                              ephemeralId: sig.ephemeralId,
                            );
                          },
                    onDecline: widget.networkRepository == null
                        ? null
                        : (sig) {
                            final p = _profileFromSignal(sig);
                            return _sendDecline(
                              p,
                              ephemeralId: sig.ephemeralId,
                            );
                          },
                    onClearHistory: () async {
                      await widget.localStore?.delete('nearby_cache');
                      if (mounted) {
                        setState(() {
                          _signalsByToken.clear();
                          _resolvedById.clear();
                        });
                      }
                    },
                  ),
                ),
              );
            },
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NotificationsScreen(
                    networkRepository: widget.networkRepository,
                    bleService: widget.bleService,
                    currentProfile: widget.currentProfile,
                    onOpenMember: widget.networkRepository == null
                        ? null
                        : (member) {
                            if (!mounted) return;
                            final repo = widget.networkRepository!;
                            final live = repo.memberById(member.id) ?? member;
                            final myId = widget.currentProfile?.id ?? '';
                            if (live.status == ConnectionStatus.accepted) {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ConnectionDetailsScreen(
                                    member: live,
                                    currentUserId: myId,
                                    networkRepository: repo,
                                    bleService: widget.bleService,
                                    currentProfile: widget.currentProfile,
                                  ),
                                ),
                              );
                              return;
                            }
                            if (live.status == ConnectionStatus.pending &&
                                live.isIncoming) {
                              final p = UserProfile(
                                id: live.id,
                                displayName: live.displayName,
                                headline: live.headline,
                                bio: live.bio,
                                handle: live.handle,
                                avatarUrl: live.avatarUrl,
                                skills: live.skills,
                                interests: live.interests,
                              );
                              _openPublicProfile(
                                p,
                                _sharedInterestsFor(p),
                                ephemeralId: live.ephemeralId,
                              );
                              return;
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'This connection request is no longer active.',
                                ),
                              ),
                            );
                          },
                  ),
                ),
              );
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_rounded),
                if ((widget.networkRepository?.unreadNotificationCount ?? 0) >
                    0)
                  Positioned(
                    right: -1,
                    top: -1,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: NexoraColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: NexoraColors.bgSurface,
              border: Border.all(
                color: isActive
                    ? NexoraColors.primary
                    : Colors.white.withOpacity(0.5),
                width: isActive ? 1.5 : 1.0,
              ),
            ),
            child: Stack(
              children: [
                const Positioned(
                  left: -6,
                  top: 38,
                  child: IgnorePointer(
                    child: Text(
                      'NEARBY',
                      style: TextStyle(
                        color: Color(0x140D0D0D),
                        fontSize: 72,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -3.0,
                        height: 0.9,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      LivingRadarOrbs(
                        isActive: isActive,
                        isTabVisible: widget.isTabVisible,
                        signals: radarSignals,
                        onSignalTap: (sig) {
                          if (!sig.hasPreview) return;
                          final profile = UserProfile(
                            id: peerIdOf(sig),
                            displayName: sig.displayName.trim(),
                            headline: sig.headline,
                            bio: sig.bio,
                            roleLabel: sig.roleLabel,
                            statusLabel: sig.statusLabel,
                            availabilityTag: sig.availabilityTag,
                            handle: sig.handle,
                            avatarUrl: sig.avatarPath.isNotEmpty
                                ? sig.avatarPath
                                : null,
                            skills: sig.skills,
                            interests: sig.interests,
                          );
                          _openPublicProfile(
                            profile,
                            _sharedInterestsFor(profile),
                            ephemeralId: sig.ephemeralId,
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: NexoraColors.bgCanvas.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: NexoraColors.borderSubtle,
                          ),
                        ),
                        child: const Text(
                          'Uses rotating temporary IDs. '
                          'No personal info broadcast.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: NexoraColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Material(
                              color: isActive
                                  ? NexoraColors.bgSurfaceElevated
                                  : NexoraColors.primary,
                              borderRadius: BorderRadius.circular(999),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: _busy ? null : _toggleDiscovery,
                                child: Container(
                                  height: 54,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    border: isActive
                                        ? Border.all(
                                            color: NexoraColors.primary
                                                .withOpacity(0.5),
                                          )
                                        : null,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: const BoxDecoration(
                                          color: NexoraColors.bgCanvas,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isActive
                                              ? Icons.pause_rounded
                                              : Icons.radar_rounded,
                                          color: NexoraColors.accent,
                                          size: 19,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          isActive
                                              ? 'Pause Discovery'
                                              : 'Start Discovery',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: isActive
                                                ? NexoraColors.textPrimary
                                                : NexoraColors.bgCanvas,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 34,
                                        child: Icon(
                                          Icons.arrow_forward_rounded,
                                          color: isActive
                                              ? NexoraColors.textPrimary
                                              : NexoraColors.bgCanvas,
                                          size: 18,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_state == DiscoveryState.active ||
                              _state == DiscoveryState.paused) ...[
                            const SizedBox(width: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(64, 54),
                                shape: const StadiumBorder(),
                                side: const BorderSide(
                                  color: NexoraColors.borderSubtle,
                                ),
                              ),
                              onPressed: _busy ? null : _stopDiscovery,
                              child: const Text('Stop'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_state == DiscoveryState.permissionDenied) ...[
            const SizedBox(height: 12),
            NexoraStateCard(
              icon: Icons.bluetooth_disabled_rounded,
              title: 'Bluetooth permission required',
              message:
                  'Allow Nearby Devices permission in Android settings to discover participating people nearby.',
              accentColor: NexoraColors.warning,
              actionLabel: 'Open Settings',
              onAction: widget.bleService.openAppSettings,
            ),
          ],
          if (_state == DiscoveryState.bluetoothOff) ...[
            const SizedBox(height: 12),
            NexoraStateCard(
              icon: Icons.bluetooth_disabled_rounded,
              title: 'Bluetooth is turned off',
              message:
                  'Turn on Bluetooth on your device and retry to start opt-in nearby discovery.',
              accentColor: NexoraColors.warning,
              actionLabel: 'Retry',
              onAction: _toggleDiscovery,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            NexoraStateCard(
              icon: Icons.error_outline_rounded,
              title: 'Discovery error',
              message: _error!,
              accentColor: NexoraColors.error,
              actionLabel: 'Retry',
              onAction: _loadStatus,
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final filter = _filters[index];
                final selected = filter == _selectedFilter;
                return ChoiceChip(
                  label: Text(filter),
                  showCheckmark: false,
                  selected: selected,
                  selectedColor: NexoraColors.primary.withOpacity(0.16),
                  onSelected: (_) => setState(() => _selectedFilter = filter),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Nearby People',
            style: TextStyle(
              color: NexoraColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(height: 12),
          if (signals.isEmpty)
            const NexoraStateCard(
              icon: Icons.bluetooth_searching_rounded,
              title: 'No people nearby yet',
              message:
                  'Nearby signals appear here once participating devices opt in. Profiles are verified via rotating temporary IDs.',
            )
          else if (_resolvedById.isNotEmpty)
            ..._resolvedById.values
                .where((p) => !blockedIds.contains(p.id))
                .map((profile) {
              final shared = _sharedInterestsFor(profile);
              final connState = _connectionStateFor(profile.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: NearbyUserCard(
                  profile: profile,
                  sharedInterests: shared,
                  connectionState: connState,
                  onViewProfile: () => _openPublicProfile(profile, shared),
                  onConnect: connState == NearbyConnectionState.none &&
                          widget.networkRepository != null
                      ? () => _sendConnect(profile, shared)
                      : null,
                ),
              );
            })
          else if (_signalsByToken.values.any((s) => s.hasPreview))
            _buildPreviewList(signals)
          else if (_resolving)
            const Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: NexoraColors.bgSurfaceElevated,
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                title: Text(
                  'Verifying nearby profile...',
                  style: TextStyle(
                    color: NexoraColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Seen recently · Nearby',
                  style: TextStyle(
                    color: NexoraColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            NexoraStateCard(
              icon: Icons.bluetooth_connected_rounded,
              title: '${signals.length} nearby device(s) detected',
              message: _resolveMessage ??
                  'Raw BLE IDs stay hidden for privacy until verified.',
              actionLabel: 'Retry',
              onAction: _resolveNearbyProfiles,
            ),
        ],
      ),
    );
  }
}
