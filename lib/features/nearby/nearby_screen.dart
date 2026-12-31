import 'discovery_card.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/widgets/micro_motion.dart';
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
    this.prepareAvatar,
    this.onDiscoveryStateChanged,
    this.isTabVisible = true,
    this.card=const DiscoveryCard(),this.openUntil,this.openFor='',this.onAvailability,this.onCardChanged,
  });

  final BleService bleService;
  final LocalStore? localStore;
  final UserProfile? currentProfile;
  final NetworkRepository? networkRepository;
  final ExploreRepository? exploreRepository;
  final NearbyProfileResolver? profileResolver;
  final Future<void> Function(String?)? prepareAvatar;
  final ValueChanged<bool>? onDiscoveryStateChanged;
  final bool isTabVisible;
  final DiscoveryCard card;
  final DateTime? openUntil;
  final String openFor;
  final ValueChanged<String>? onAvailability;
  final ValueChanged<DiscoveryCard>? onCardChanged;

  @override
  State<NearbyScreen> createState() => NearbyScreenState();
}

class NearbyScreenState extends State<NearbyScreen>
    with WidgetsBindingObserver {
  int _statusRevision = 0;
  String get _cacheKey =>
      nearbyStorageKey(widget.currentProfile?.id ?? 'guest');

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) syncStatus();
  }

  @override
  void didUpdateWidget(covariant NearbyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isTabVisible && widget.isTabVisible) syncStatus();
  }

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
  final Map<String, String> _verifiedPeers = {};
  final Set<String> _fetchingPeerKeys = {};
  final _historyChangesController = StreamController<void>.broadcast();
  bool _resolving = false;
  String? _resolveMessage;
  StreamSubscription<NearbySignal>? _signalSubscription;
  StreamSubscription<void>? _networkSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    syncStatus();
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
    final json = await store.readJson(_cacheKey);
    final rawList = json?['signals'];
    if (rawList is! List || !mounted) return;
    var loaded = false;
    for (final item in rawList) {
      if (item is Map) {
        final sig = NearbySignal.fromMap(item);
        if (sig.ephemeralId.isNotEmpty) {
          _signalsByToken.putIfAbsent(sig.ephemeralId, () => sig);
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
    await store.writeJson(_cacheKey, {'signals': list});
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
              'Reading public profiles over Bluetooth. Keep both phones nearby.';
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
    WidgetsBinding.instance.removeObserver(this);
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

  String? _memberAvatar(String token, String? remote) {
    // Connection rows have a single photo field. Keep the BLE thumbnail
    // usable offline even when a later online profile lookup succeeds.
    final nearby = _signalsByToken[token]?.avatarPath;
    return nearby != null && nearby.isNotEmpty ? nearby : remote;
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
          avatarUrl: _memberAvatar(ephemeralId, profile.avatarUrl),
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
        if (after == ConnectionStatus.accepted && before != after) {
          celebrateConnection(context);
        }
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
      final key = _verifiedPeers[sig.ephemeralId] ??
          sig.displayName.trim().toLowerCase();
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
          seenAt: merged.seenAt, openFor:merged.openFor,openUntil:merged.openUntil,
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

  Future<void> _hydratePeerFromSupabase(
    NearbySignal sig, {
    bool force = false,
  }) async {
    if (!SupabaseConfig.isInitialized) return;
    final key = sig.ephemeralId;
    if (key.isEmpty ||
        (!force && _remotePeerCache.containsKey(key)) ||
        _fetchingPeerKeys.contains(key)) {
      return;
    }
    _fetchingPeerKeys.add(key);
    try {
      final sync = SupabaseProfileSync(client: Supabase.instance.client);
      final matches =
          await SupabaseBleTokenService(client: Supabase.instance.client)
              .resolveTokens([key]);
      if (!mounted) return;
      if (matches.length == 1 &&
          matches.single.displayName.trim() == sig.displayName.trim()) {
        _verifiedPeers[key] = matches.single.id;
        _syncSkillPeers();
      }
      final remote = await sync.fetchPeerProfile(
        fallback: _profileFromSignal(sig),
      );
      if (!mounted) return;
      if (remote == null || !remote.isPublic) {
        if (force) setState(() => _remotePeerCache.remove(key));
        return;
      }
      _remotePeerCache[key] = remote;
      setState(() {});
      final repo = widget.networkRepository;
      if (repo is InMemoryNetworkRepository && !sig.roleLabel.endsWith(' card')) {
        repo.syncMemberPreview(
          displayName: remote.displayName,
          ephemeralId: sig.ephemeralId,
          headline: remote.headline,
          bio: remote.bio,
          handle: remote.handle,
          avatarUrl: _memberAvatar(key, remote.avatarUrl),
          skills: remote.skills,
          interests: remote.interests,
        );
      }
    } finally {
      _fetchingPeerKeys.remove(key);
    }
  }

  NearbySignal _withRemoteAvatar(NearbySignal s) {
    final key = s.ephemeralId;
    if (s.avatarPath.isNotEmpty) return s;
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
    final remote = sig.roleLabel.endsWith(' card')?null:_remotePeerCache[sig.ephemeralId];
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
      id: _verifiedPeers[sig.ephemeralId] ?? stableId,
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
              photoChanges: _historyChangesController.stream,
              latestThumbnail: () {
                final live = _signalsByToken[ephemeralId];
                if (live == null || live.avatarPath.isEmpty) return null;
                return live.avatarPath;
              },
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
      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 500) {
            return NexoraStateCard(
              icon: Icons.filter_list_rounded,
              title: 'No matches for $_selectedFilter',
              message: 'Try switching to All to see everyone detected nearby.',
              actionLabel: 'Show All',
              onAction: () => setState(() => _selectedFilter = 'All'),
            );
          }
          return Card(
            color: context.palette.bgSurface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.filter_list_rounded,
                    color: context.palette.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No matches for $_selectedFilter',
                          style: TextStyle(
                            color: context.palette.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Try switching to All to see everyone detected nearby.',
                          style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () => setState(() => _selectedFilter = 'All'),
                    child: const Text('Show All'),
                  ),
                ],
              ),
            ),
          );
        },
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
            networkRepository:widget.networkRepository,
            signal:_liveTokens.contains(sig.ephemeralId)?sig:null,
            profile: profile,
            thumbnail: sig.avatarPath,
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

  Future<void> refresh() async {
    await syncStatus();
    if (!mounted || _state != DiscoveryState.active) return;
    final service = widget.bleService;
    if (service is MethodChannelBleService) {
      await service.refreshPreviews(_liveTokens);
    }
    if (widget.profileResolver != null) await _resolveNearbyProfiles();
    if (!mounted) return;
    final peers = _signalsByToken.values
        .where(
          (signal) =>
              signal.hasPreview && _liveTokens.contains(signal.ephemeralId),
        )
        .toList();
    await Future.wait(
      peers.map((peer) => _hydratePeerFromSupabase(peer, force: true)),
    );
  }

  Future<void> syncStatus() async {
    if (_busy) return;
    final revision = ++_statusRevision;
    try {
      final status = await widget.bleService.getStatus();
      if (!mounted || revision != _statusRevision) return;
      final changed = (_state == DiscoveryState.active) !=
          (status == DiscoveryState.active);
      setState(() {
        _state = status;
        _error = null;
      });
      if (changed) {
        widget.onDiscoveryStateChanged?.call(status == DiscoveryState.active);
      }
    } catch (_) {
      if (mounted && revision == _statusRevision) {
        setState(() => _error = 'Unable to check Bluetooth status. Try again.');
      }
    }
  }

  Future<void> _toggleDiscovery() async {
    if (_busy) return;
    _statusRevision++;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final isPublic = widget.currentProfile?.isPublic ?? true;
      final preview = isPublic
          ? (widget.currentProfile==null?null:widget.card.preview(widget.currentProfile!))
          : const <String, Object?>{};
      final avatar = isPublic ? widget.currentProfile?.avatarUrl : null;
      DiscoveryState next;
      if (_state == DiscoveryState.active) {
        next = await widget.bleService.pauseDiscovery();
        _liveTokens.clear();
      } else {
        final token = SupabaseConfig.isInitialized
            ? (await SupabaseBleTokenService(client: Supabase.instance.client)
                    .issueEphemeralId()
                    .timeout(
                      const Duration(seconds: 2),
                      onTimeout: () => null,
                    ) ??
                generateRotatingHexToken())
            : generateRotatingHexToken();
        if (!mounted) return;
        final prepare =
            widget.prepareAvatar ?? widget.bleService.updateLocalAvatar;
        await prepare(avatar)
            .timeout(const Duration(milliseconds: 900), onTimeout: () {});
        if (!mounted) return;
        // The native stream can deliver peers before startDiscovery completes.
        _liveTokens.clear();
        next = await widget.bleService.startDiscovery(
          ephemeralId: token,
          publicPreview: preview,
        );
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
    _statusRevision++;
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
      DiscoveryState.active => context.palette.success,
      DiscoveryState.paused => context.palette.warning,
      DiscoveryState.permissionDenied ||
      DiscoveryState.bluetoothOff =>
        context.palette.warning,
      _ => context.palette.textMuted,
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
      return _verifiedPeers[s.ephemeralId] ?? 'peer_$slug';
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
                fontFamily: 'NexoraPoster',
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                fontSize: 24,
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
                      await widget.localStore?.delete(_cacheKey);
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
                      decoration: BoxDecoration(
                        color: context.palette.secondary,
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
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              color: context.palette.accent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.palette.primary, width: 1.6),
              boxShadow: [
                BoxShadow(
                  color: context.palette.primary,
                  offset: const Offset(3, 4),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final heading = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LIVING NETWORK',
                        style: TextStyle(
                          fontFamily: 'NexoraPoster',
                          color: context.palette.primary,
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.9,
                          height: 0.96,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.bgSurface,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: context.palette.primary,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                statusLabel,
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
                    ],
                  );
                  final radar = Center(
                    child: LivingRadarOrbs(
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
                          avatarUrl:
                              sig.avatarPath.isNotEmpty ? sig.avatarPath : null,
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
                  );
                  final controls = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            color: context.palette.primary,
                            size: 16,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Nearby phones can read your selected card while discovery is on.',
                              style: TextStyle(
                                color: context.palette.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: context.palette.primary,
                                foregroundColor: context.palette.bgSurface,
                                disabledBackgroundColor:
                                    context.palette.bgSurfaceElevated,
                                disabledForegroundColor:
                                    context.palette.textMuted,
                                minimumSize: const Size(48, 52),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: _busy ? null : _toggleDiscovery,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isActive
                                        ? Icons.pause_rounded
                                        : Icons.radar_rounded,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      isActive
                                          ? 'Pause Discovery'
                                          : 'Start Discovery',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_state == DiscoveryState.active ||
                              _state == DiscoveryState.paused) ...[
                            const SizedBox(width: 9),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                backgroundColor: context.palette.bgSurface,
                                foregroundColor: context.palette.primary,
                                minimumSize: const Size(66, 52),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                side: BorderSide(
                                  color: context.palette.primary,
                                  width: 1.3,
                                ),
                              ),
                              onPressed: _busy ? null : _stopDiscovery,
                              child: const Text('Stop'),
                            ),
                          ],
                        ],
                      ),
                      if(widget.currentProfile!=null && widget.onCardChanged!=null)
                      Wrap(alignment:WrapAlignment.center,spacing:6,children:[
                        TextButton.icon(icon:const Icon(Icons.badge_outlined,size:18),label:Text(widget.card.label),onPressed:_busy?null:()async{
                          final choice=await Navigator.push<DiscoveryCard>(context,MaterialPageRoute(builder:(_)=>CardEditor(profile:widget.currentProfile!,card:widget.card)));
                          if(choice!=null&&mounted)widget.onCardChanged?.call(choice);
                        }),
                        if(widget.currentProfile!.isPublic&&widget.onAvailability!=null)
                        TextButton.icon(icon:const Icon(Icons.timer_outlined,size:18),label:Text(widget.openUntil==null?'Open for 10 min':'End · ${widget.openFor}'),onPressed:_busy?null:()async{
                          if(widget.openUntil!=null){widget.onAvailability?.call('');return;}
                          if(!isActive){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Start discovery to share your status.')));return;}
                          final topic=await chooseAvailability(context);
                          if(mounted&&topic!=null&&_state==DiscoveryState.active&&widget.currentProfile?.isPublic==true)widget.onAvailability?.call(topic);
                        }),
                      ]),
                    ],
                  );
                  if (constraints.maxWidth >= 540) {
                    return Row(
                      children: [
                        Expanded(child: radar),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              heading,
                              const SizedBox(height: 18),
                              controls,
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      heading,
                      const SizedBox(height: 6),
                      radar,
                      const SizedBox(height: 4),
                      controls,
                    ],
                  );
                },
              ),
            ),
          ),
          if (_state == DiscoveryState.permissionDenied) ...[
            const SizedBox(height: 12),
            NexoraStateCard(
              icon: Icons.bluetooth_disabled_rounded,
              title: 'Bluetooth permission required',
              message:
                  'Allow Nearby Devices permission in Android settings to discover participating people nearby.',
              accentColor: context.palette.warning,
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
              accentColor: context.palette.warning,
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
              accentColor: context.palette.error,
              actionLabel: 'Retry',
              onAction: syncStatus,
            ),
          ],
          const SizedBox(height: 25),
          Text(
            'Nearby People',
            style: TextStyle(
              fontFamily: 'NexoraPoster',
              color: context.palette.textPrimary,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.35,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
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
                  selectedColor: context.palette.primary,
                  backgroundColor: context.palette.bgSurface,
                  side: BorderSide(color: context.palette.primary),
                  labelStyle: TextStyle(
                    color: selected
                        ? context.palette.bgSurface
                        : context.palette.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _selectedFilter = filter),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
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
                  networkRepository:widget.networkRepository,
                  onDecline:connState==NearbyConnectionState.incoming?()=>_sendDecline(profile):null,
                  profile: profile,
                  sharedInterests: shared,
                  connectionState: connState,
                  onViewProfile: () => _openPublicProfile(profile, shared),
                  onConnect: (connState == NearbyConnectionState.none||connState==NearbyConnectionState.incoming) &&
                          widget.networkRepository != null
                      ? () => _sendConnect(profile, shared)
                      : null,
                ),
              );
            })
          else if (_signalsByToken.values.any((s) => s.hasPreview))
            _buildPreviewList(signals)
          else if (_resolving)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: context.palette.bgSurfaceElevated,
                  child: const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                title: Text(
                  'Verifying nearby profile...',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Seen recently · Nearby',
                  style: TextStyle(
                    color: context.palette.textSecondary,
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
