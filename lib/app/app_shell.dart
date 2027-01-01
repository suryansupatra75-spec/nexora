import '../features/network/presentation/offline_exchange.dart';
import '../features/nearby/discovery_card.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../core/widgets/micro_motion.dart';
import 'package:nexora/core/widgets/nexora_refresh.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../core/ble/avatar_source.dart';
import '../core/ble/ble_models.dart';
import '../core/ble/ble_service.dart';
import '../core/config/supabase_config.dart';
import '../core/media/media_picker_service.dart';
import '../core/storage/local_store.dart';
import '../core/supabase/profile_portfolio.dart';
import '../core/supabase/supabase_ble_token_service.dart';
import '../core/supabase/supabase_profile_sync.dart';
import '../core/theme/nexora_colors.dart';
import '../core/theme/motion.dart';
import '../features/nearby/widgets/nearby_user_card.dart';
import '../core/widgets/top_notification_orb.dart';
import '../features/auth/domain/auth_models.dart';
import '../features/explore/data/in_memory_explore_repository.dart';
import '../features/explore/domain/explore_models.dart';
import '../features/explore/explore_screen.dart';
import '../features/messages/messages_screen.dart';
import '../features/nearby/nearby_screen.dart';
import '../features/network/data/in_memory_network_repository.dart';
import '../features/network/data/hybrid_delivery.dart';
import '../features/network/domain/network_models.dart';
import '../features/network/network_screen.dart';
import '../features/profile/domain/user_profile.dart';
import '../features/profile/presentation/public_profile_screen.dart';
import '../features/profile/profile_screen.dart';

/// Persistent 5-tab navigation shell matching docs/DESIGN.md.
class NexoraAppShell extends StatefulWidget {
  const NexoraAppShell({
    super.key,
    required this.bleService,
    required this.localStore,
    required this.authRepository,
    required this.networkRepository,
    required this.exploreRepository,
    required this.user,
    this.mediaPickerService,
  });

  final BleService bleService;
  final LocalStore localStore;
  final AuthRepository authRepository;
  final NetworkRepository networkRepository;
  final ExploreRepository exploreRepository;
  final AuthUser user;
  final MediaPickerService? mediaPickerService;

  @override
  State<NexoraAppShell> createState() => _NexoraAppShellState();
}

class _NexoraAppShellState extends State<NexoraAppShell> {
  int _selectedIndex = 0;
  int _networkSectionNonce = 0;
  bool? _networkShowRequests;
  late UserProfile _profile;
  late final MediaPickerService _mediaPickerService;
  SupabaseProfileSync? _profileSync;
  StreamSubscription<PeerConnectionAction>? _peerActionSub;
  StreamSubscription<String>? _navSub;
  StreamSubscription<void>? _networkSub;
  Timer? _autoPauseTimer;
  final _nearby = GlobalKey<NearbyScreenState>();
  DiscoveryCard _card = const DiscoveryCard();
  String _topic = '';
  DateTime? _until;
  Timer? _availabilityTimer;
  Map<String, Object?> _preview(UserProfile profile) {
    final data = _card.preview(profile);
    if (data.isNotEmpty && _until?.isAfter(DateTime.now()) == true) {
      data['openFor'] = _topic;
      data['openUntil'] = _until!.millisecondsSinceEpoch;
    }
    return data;
  }

  Future<void> _publishCard() async {
    try {
      await widget.bleService.updatePublicPreview(_preview(_profile));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update Bluetooth. Restart discovery to retry.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _chooseAvailability() async {
    if (_until != null) {
      _availability('');
      return;
    }
    await _nearby.currentState?.syncStatus();
    if (!mounted || !_profile.isPublic) return;
    if (_nearby.currentState?.isDiscovering != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Start discovery in Nearby first.')),
      );
      return;
    }
    final topic = await chooseAvailability(context);
    if (!mounted || topic == null) return;
    await _nearby.currentState?.syncStatus();
    if (mounted &&
        _nearby.currentState?.isDiscovering == true &&
        _profile.isPublic) {
      _availability(topic);
    }
  }

  void _availability(String topic) {
    _availabilityTimer?.cancel();
    setState(() {
      _topic = topic;
      _until = topic.isEmpty
          ? null
          : DateTime.now().add(const Duration(minutes: 10));
    });
    if (topic.isNotEmpty) {
      _availabilityTimer = Timer(const Duration(minutes: 10), () {
        if (mounted) _availability('');
      });
    }
    _publishCard();
  }

  final _avatarSource = AvatarSource();

  Future<void> _prepareAvatar(String? source) async {
    try {
      await _avatarSource.prepare(
        source,
        widget.user.id,
        (path) async {
          if (mounted) await widget.bleService.updateLocalAvatar(path);
        },
      );
    } catch (_) {
      // A profile photo must not block scanning.
    }
  }

  final _removed = <String, Set<String>>{};
  bool _dirty = false;
  int _revision = 0;
  Future<void> _writes = Future.value();

  Future<void> _cacheProfile() => widget.localStore.writeJson(
        profileStorageKey(widget.user.id),
        {
          ..._profile.toLocalJson(),
          'discoveryCard': _card.toJson(),
          ..._avatarSource.cache,
          'needsSync': _dirty,
          'removed': _removed.map((k, v) => MapEntry(k, v.toList())),
        },
      );

  void _queueSync() {
    if (_profileSync == null) return;
    final revision = _revision;
    _writes = _writes.then((_) async {
      if (!mounted || !_dirty || revision != _revision) return;
      try {
        await _uploadAndSyncProfile(_profile);
      } catch (error) {
        debugPrint('Profile sync pending: $error');
      }
      if (mounted && _dirty && revision == _revision) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Saved on this phone. Pull down on Profile to retry sync.',
            ),
          ),
        );
      }
    });
  }

  Future<void> _refresh() async {
    final index = _selectedIndex;
    final network = widget.networkRepository;
    final explore = widget.exploreRepository;
    try {
      if (index == 0) {
        await _nearby.currentState?.refresh();
      } else if (index == 1 && explore is InMemoryExploreRepository) {
        await explore.hydrateRemote();
      } else if ((index == 2 || index == 3) &&
          network is InMemoryNetworkRepository) {
        await network.hydrateRemote();
      } else if (index == 4) {
        if (_dirty) _queueSync();
        await _writes;
        if (mounted && !_dirty) await _loadRemoteProfile();
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not refresh. Pull down to retry.'),
          ),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _mediaPickerService =
        widget.mediaPickerService ?? MethodChannelMediaPickerService();
    _profile = UserProfile(
      id: widget.user.id,
      displayName: widget.user.displayName,
    );
    if (SupabaseConfig.isInitialized && isValidUuid(widget.user.id)) {
      _profileSync = SupabaseProfileSync(client: Supabase.instance.client);
    }
    _initProfiles();
    final netRepo = widget.networkRepository;
    if (netRepo is InMemoryNetworkRepository) {
      _autoSync = NearbyAutoSync(netRepo, () => _profile, (message) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
      });
      netRepo.hydrateRemote();
    }
    _syncBlockedNames();
    _peerActionSub = widget.bleService.peerActions.listen(_handlePeerAction);
    _navSub = widget.bleService.navigationEvents.listen(_handleNavigateTab);
    _networkSub = widget.networkRepository.changes.listen((_) {
      _syncBlockedNames();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _autoSync?.dispose();
    _availabilityTimer?.cancel();
    _prepareAvatar(null);
    _autoPauseTimer?.cancel();
    _peerActionSub?.cancel();
    _navSub?.cancel();
    _networkSub?.cancel();
    super.dispose();
  }

  void _handleNavigateTab(String tab) {
    if (!mounted) return;
    switch (tab) {
      case 'requests':
        setState(() {
          _selectedIndex = 2;
          _networkShowRequests = true;
          _networkSectionNonce++;
        });
        break;
      case 'connections':
        setState(() {
          _selectedIndex = 2;
          _networkShowRequests = false;
          _networkSectionNonce++;
        });
        break;
      case 'messages':
        setState(() => _selectedIndex = 3);
        break;
    }
  }

  void _syncBlockedNames() {
    try {
      widget.bleService.updateBlockedNames(
        widget.networkRepository.blockedMemberNames.values.toList(),
      );
    } catch (_) {}
  }

  Future<void> _pauseDiscovery() async {
    try {
      await widget.bleService.pauseDiscovery();
    } catch (_) {
      // Read the actual adapter state even if the pause request failed.
    }
    if (mounted) await _nearby.currentState?.syncStatus();
  }

  void _scheduleAutoPause() {
    _autoPauseTimer?.cancel();
    final hours = _profile.autoPauseHours.clamp(1, 12).toInt();
    _autoPauseTimer = Timer(Duration(hours: hours), () {
      if (!mounted || !_profile.discoveryEnabled) return;
      _pauseDiscovery();
    });
  }

  void _cancelAutoPause() {
    _autoPauseTimer?.cancel();
    _autoPauseTimer = null;
  }

  NearbyAutoSync? _autoSync;
  final _assembler = MessageAssembler();

  Future<void> _handlePeerAction(PeerConnectionAction action) async {
    final name = action.displayName.trim();
    if (name.isEmpty) {
      return;
    }
    var memberId = 'peer_${name.toLowerCase().replaceAll(' ', '_')}';
    final token = action.senderEphemeralId;
    if (token.isNotEmpty) {
      final known = [
        ...widget.networkRepository.acceptedConnections,
        ...widget.networkRepository.pendingRequests,
      ].where((peer) => peer.ephemeralId == token).toList();
      if (known.length == 1) {
        memberId = known.single.id;
      } else if (_profileSync != null) {
        final matches =
            await SupabaseBleTokenService(client: Supabase.instance.client)
                .resolveTokens([token]).timeout(
          const Duration(seconds: 3),
          onTimeout: () => [],
        );
        if (!mounted) {
          return;
        }
        if (matches.length == 1 && matches.single.displayName.trim() == name) {
          memberId = matches.single.id;
        }
      }
    }
    if (widget.networkRepository.blockedUserIds.contains(memberId)) {
      return;
    }
    final knownPeer = widget.networkRepository.memberById(memberId);
    if (action.type != 'req' &&
        (knownPeer == null ||
            (knownPeer.ephemeralId.isNotEmpty &&
                knownPeer.ephemeralId != token &&
                !isValidUuid(memberId)))) {
      return;
    }
    final avatar = action.avatarPath.isNotEmpty ? action.avatarPath : null;

    if (action.type == 'req') {
      final result = await widget.networkRepository.receiveIncomingRequest(
        ConnectionMember(
          id: memberId,
          displayName: name,
          headline: action.headline,
          handle: action.handle,
          avatarUrl: avatar,
          ephemeralId: action.senderEphemeralId,
        ),
      );
      if (result == ConnectionStatus.accepted) {
        if (mounted && knownPeer?.status == ConnectionStatus.pending) {
          celebrateConnection(context);
        }
        if (action.senderEphemeralId.isNotEmpty) {
          await widget.bleService.sendPeerAction(
            targetEphemeralId: action.senderEphemeralId,
            type: 'acc',
            displayName: _profile.displayName,
            headline: _profile.headline,
            handle: _profile.effectiveHandle,
          );
        }
        if (mounted) {
          TopNotificationOrb.show(
            context,
            title: 'Connected with $name',
            body: 'Tap to view profile or start chatting.',
            avatarUrl: avatar,
            actionLabel: 'View',
            onTap: () => _handleNavigateTab('connections'),
          );
        }
      } else if (mounted) {
        TopNotificationOrb.show(
          context,
          title: name,
          body: 'Sent you a connection request',
          avatarUrl: avatar,
          actionLabel: 'View',
          onTap: () => _handleNavigateTab('requests'),
        );
      }
    } else if (action.type == 'acc') {
      if (knownPeer == null ||
          knownPeer.status != ConnectionStatus.pending ||
          knownPeer.isIncoming) return;
      await widget.networkRepository.receiveRequestAccepted(
        memberId,
        displayName: name,
        headline: action.headline,
        avatarUrl: avatar,
        ephemeralId: action.senderEphemeralId,
      );
      if (mounted) {
        celebrateConnection(context);
        TopNotificationOrb.show(
          context,
          title: name,
          body: 'Accepted your connection request!',
          avatarUrl: avatar,
          actionLabel: 'View',
          onTap: () => _handleNavigateTab('connections'),
        );
      }
    } else if (action.type == 'dec') {
      await widget.networkRepository.receiveRequestDeclined(memberId);
      if (mounted) {
        TopNotificationOrb.show(
          context,
          title: name,
          body: 'Declined your connection request',
          avatarUrl: avatar,
        );
      }
    } else if (action.type == 'msg') {
      if (knownPeer == null ||
          knownPeer.status == ConnectionStatus.rejected ||
          (knownPeer.status == ConnectionStatus.pending &&
              knownPeer.isIncoming)) {
        return;
      }
      final decoded =
          _assembler.receive(memberId, action.headline, action.body);
      if (decoded == null ||
          decoded.body.trim().isEmpty ||
          decoded.body.startsWith('nxfile:')) {
        return;
      }
      final msgBody = decoded.body.trim();
      if (decoded.id != null &&
          widget.networkRepository
              .messagesWith(memberId)
              .any((message) => message.id == decoded.id)) return;
      try {
        await widget.networkRepository.receiveIncomingMessage(
          messageId: decoded.id,
          memberId: memberId,
          displayName: name,
          body: msgBody,
          headline: decoded.id == null ? action.headline : '',
          handle: action.handle,
          avatarUrl: avatar,
        );
        if (mounted) {
          TopNotificationOrb.show(
            context,
            title: name,
            body: msgBody,
            avatarUrl: avatar,
            actionLabel: 'Reply',
            onTap: () {
              if (mounted) setState(() => _selectedIndex = 3);
            },
          );
        }
      } on NetworkFailure {
        // Ignore messages from blocked or unconnected peers.
      }
    }
  }

  Future<void> _initProfiles() async {
    await _loadLocalProfile();
    if (!mounted) return;
    if (_dirty) {
      _queueSync();
    } else {
      await _loadRemoteProfile();
    }
  }

  Future<void> _loadLocalProfile() async {
    final cached =
        await widget.localStore.readJson(profileStorageKey(widget.user.id));
    final json = cached ?? await widget.localStore.readJson('my_profile');
    if (json == null || !mounted || _revision != 0) return;
    final loaded = UserProfile.fromLocalJson(json);
    if (loaded.id.isNotEmpty && loaded.id != widget.user.id) return;
    if (cached == null && loaded.id != widget.user.id) return;
    _card = DiscoveryCard.restore(json['discoveryCard']);
    _dirty = _profileSync != null &&
        (json['needsSync'] == true ||
            (cached == null &&
                portfolioIds(loaded).values.any((ids) => ids.isNotEmpty)));
    final pending = json['removed'];
    if (pending is Map) {
      for (final table in portfolioTables) {
        final ids = pending[table];
        if (ids is List) _removed[table] = ids.whereType<String>().toSet();
      }
    }
    final savedUrl = json['avatarSourceUrl'];
    final savedPath = json['avatarSourcePath'];
    if (savedUrl is String &&
        savedPath is String &&
        savedUrl == loaded.avatarUrl) {
      _avatarSource.remember(savedUrl, savedPath);
    }
    final resolved = loaded.displayName.trim().isEmpty
        ? loaded.copyWith(
            id: widget.user.id,
            displayName: widget.user.displayName,
          )
        : loaded.copyWith(id: widget.user.id);
    setState(() => _profile = resolved);
    if (cached == null) await _cacheProfile();
    if (!mounted) return;
    if (resolved.discoveryEnabled) _scheduleAutoPause();
    try {
      await widget.bleService.updatePublicPreview(
        _preview(resolved),
      );
    } catch (_) {}
    unawaited(_prepareAvatar(resolved.isPublic ? resolved.avatarUrl : null));
    await widget.exploreRepository.updateMySkills(
      canTeach: resolved.skills,
      wantToLearn: resolved.wantedSkills,
    );
  }

  Future<void> _loadRemoteProfile() async {
    final sync = _profileSync;
    if (sync == null) return;
    final revision = _revision;
    final remote = await sync.fetchOwnProfile(
      widget.user.id,
      fallback: _profile,
    );
    if (remote == null || !mounted || revision != _revision || _dirty) return;
    setState(
      () => _profile =
          remote.copyWith(discoveryEnabled: _profile.discoveryEnabled),
    );
    _cacheProfile();
    _prepareAvatar(remote.isPublic ? remote.avatarUrl : null);
    try {
      await widget.bleService.updatePublicPreview(
        _preview(remote),
      );
    } catch (_) {}
    await widget.exploreRepository.updateMySkills(
      canTeach: remote.skills,
      wantToLearn: remote.wantedSkills,
    );
  }

  Future<void> _uploadAndSyncProfile(UserProfile next) async {
    final sync = _profileSync;
    if (sync == null) return;
    final revision = _revision;
    final deleted = _removed.map((k, v) => MapEntry(k, v.toList()));
    var mediaPending = false;
    var resolved = next;
    final localAvatar = next.avatarUrl;
    if (localAvatar != null &&
        localAvatar.trim().isNotEmpty &&
        !localAvatar.toLowerCase().startsWith('https://')) {
      final url = await sync.uploadProfileImage(
        userId: next.id,
        localPath: localAvatar,
        kind: 'avatar',
      );
      if (url != null) {
        _avatarSource.remember(url, localAvatar);
        resolved = resolved.copyWith(avatarUrl: url);
      } else {
        mediaPending = true;
      }
    }
    final localCover = next.coverUrl;
    if (localCover != null &&
        localCover.trim().isNotEmpty &&
        !localCover.toLowerCase().startsWith('https://')) {
      final url = await sync.uploadProfileImage(
        userId: next.id,
        localPath: localCover,
        kind: 'cover',
      );
      if (url != null) {
        resolved = resolved.copyWith(coverUrl: url);
      } else {
        mediaPending = true;
      }
    }
    if (!mounted || revision != _revision) return;
    final success = await sync.pushOwnProfile(resolved, removed: deleted);
    if (!mounted || revision != _revision || !success) return;
    _dirty = mediaPending;
    _removed.clear();
    setState(
      () => _profile = resolved.copyWith(
        discoveryEnabled: _profile.discoveryEnabled,
      ),
    );
    await _cacheProfile();
  }

  void _updateProfile(UserProfile next) {
    if (next.id != widget.user.id) return;
    _revision++;
    _dirty = _profileSync != null;
    if (_dirty) {
      final oldIds = portfolioIds(_profile);
      final newIds = portfolioIds(next);
      for (final table in portfolioTables) {
        final removed = _removed.putIfAbsent(table, () => <String>{});
        removed
            .addAll(oldIds[table]!.where((id) => !newIds[table]!.contains(id)));
        removed.removeAll(newIds[table]!);
      }
    }
    final wasDiscoveryEnabled = _profile.discoveryEnabled;
    final prevAutoPauseHours = _profile.autoPauseHours;
    _autoSync?.cancel();
    setState(() => _profile = next);
    _cacheProfile();
    _queueSync();
    try {
      widget.bleService.updatePublicPreview(
        _preview(next),
      );
    } catch (_) {}
    try {
      _prepareAvatar(
        next.isPublic ? next.avatarUrl : null,
      );
    } catch (_) {}
    widget.exploreRepository.updateMySkills(
      canTeach: next.skills,
      wantToLearn: next.wantedSkills,
    );
    if (!next.isPublic && _until != null) _availability('');
    if (wasDiscoveryEnabled && !next.discoveryEnabled) {
      _cancelAutoPause();
      _pauseDiscovery();
    } else if (next.discoveryEnabled &&
        (!wasDiscoveryEnabled || prevAutoPauseHours != next.autoPauseHours)) {
      _scheduleAutoPause();
    }
  }

  void _handleDiscoveryStateChanged(bool active) {
    if (active) {
      _scheduleAutoPause();
    } else {
      _cancelAutoPause();
    }
    if (!active) _autoSync?.cancel();
    if (!active && _until != null) _availability('');
    _profileSync?.setDiscovery(widget.user.id, active && _profile.isPublic);
    if (_profile.discoveryEnabled == active) return;
    final next = _profile.copyWith(discoveryEnabled: active);
    setState(() => _profile = next);
    _cacheProfile();
  }

  void _openAuthorProfile(String authorId, String authorName) {
    final member = widget.networkRepository.memberById(authorId);
    if (member == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$authorName posted this opportunity.')),
      );
      return;
    }
    final profile = UserProfile(
      id: member.id,
      displayName: member.displayName,
      headline: member.headline,
      bio: member.bio,
      handle: member.handle,
      avatarUrl: member.avatarUrl,
      skills: member.skills,
      interests: member.interests,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicProfileScreen(
          profile: profile,
          connectionState: member.status == ConnectionStatus.accepted
              ? NearbyConnectionState.connected
              : NearbyConnectionState.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      NearbyScreen(
        key: _nearby,
        card: _card,
        prepareAvatar: _prepareAvatar,
        bleService: widget.bleService,
        localStore: widget.localStore,
        currentProfile: _profile,
        networkRepository: widget.networkRepository,
        exploreRepository: widget.exploreRepository,
        onDiscoveryStateChanged: _handleDiscoveryStateChanged,
        isTabVisible: _selectedIndex == 0,
      ),
      ExploreScreen(
        currentUserId: widget.user.id,
        currentUserName: _profile.displayName,
        exploreRepository: widget.exploreRepository,
        onAuthorTap: _openAuthorProfile,
        onSkillsChanged: (teach, learn) {
          _updateProfile(
            _profile.copyWith(skills: teach, wantedSkills: learn),
          );
        },
      ),
      NetworkScreen(
        currentUserId: widget.user.id,
        networkRepository: widget.networkRepository,
        bleService: widget.bleService,
        currentProfile: _profile,
        sectionRequestNonce: _networkSectionNonce,
        requestedShowRequests: _networkShowRequests,
      ),
      MessagesScreen(
        currentUserId: widget.user.id,
        networkRepository: widget.networkRepository,
        bleService: widget.bleService,
        currentProfile: _profile,
      ),
      ProfileScreen(
        authRepository: widget.authRepository,
        user: widget.user,
        profile: _profile,
        onProfileChanged: _updateProfile,
        card: _card,
        openFor: _topic,
        onAvailability: _chooseAvailability,
        onCardChanged: (card) {
          setState(() => _card = card);
          _cacheProfile();
          _publishCard();
        },
        mediaPickerService: _mediaPickerService,
        networkRepository: widget.networkRepository,
        latestProfile: () => _profile,
      ),
    ];

    final incomingCount = widget.networkRepository.pendingRequests
        .where((m) => m.isIncoming)
        .length;
    final unreadMessages = widget.networkRepository.totalUnreadMessages;

    return Scaffold(
      extendBody: false,
      body: NexoraRefresh(
        onRefresh: _refresh,
        child: TabReveal(
          index: _selectedIndex,
          child: IndexedStack(
            index: _selectedIndex,
            children: [
              for (var i = 0; i < screens.length; i++)
                TickerMode(enabled: i == _selectedIndex, child: screens[i]),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          decoration: BoxDecoration(
            color: context.palette.dark
                ? context.palette.bgSurfaceElevated
                : context.palette.primary,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: context.palette.textPrimary,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: context.palette.textPrimary.withOpacity(0.13),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.radar_outlined),
                selectedIcon: Icon(Icons.radar_rounded),
                label: 'Nearby',
              ),
              const NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore_rounded),
                label: 'Explore',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: incomingCount > 0,
                  label: Text('$incomingCount'),
                  child: const Icon(Icons.hub_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: incomingCount > 0,
                  label: Text('$incomingCount'),
                  child: const Icon(Icons.hub_rounded),
                ),
                label: 'Network',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: unreadMessages > 0,
                  label: Text('$unreadMessages'),
                  child: const Icon(Icons.chat_bubble_outline_rounded),
                ),
                selectedIcon: Badge(
                  isLabelVisible: unreadMessages > 0,
                  label: Text('$unreadMessages'),
                  child: const Icon(Icons.chat_bubble_rounded),
                ),
                label: 'Messages',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
