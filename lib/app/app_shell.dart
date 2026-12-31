import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../core/ble/ble_models.dart';
import '../core/ble/ble_service.dart';
import '../core/config/supabase_config.dart';
import '../core/media/media_picker_service.dart';
import '../core/storage/local_store.dart';
import '../core/supabase/supabase_profile_sync.dart';
import '../core/theme/nexora_colors.dart';
import '../core/widgets/top_notification_orb.dart';
import '../features/auth/domain/auth_models.dart';
import '../features/explore/domain/explore_models.dart';
import '../features/explore/explore_screen.dart';
import '../features/messages/messages_screen.dart';
import '../features/nearby/nearby_screen.dart';
import '../features/network/data/in_memory_network_repository.dart';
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

  void _scheduleAutoPause() {
    _autoPauseTimer?.cancel();
    final hours = _profile.autoPauseHours.clamp(1, 12).toInt();
    _autoPauseTimer = Timer(Duration(hours: hours), () {
      if (!mounted || !_profile.discoveryEnabled) return;
      try {
        widget.bleService.pauseDiscovery();
      } catch (_) {}
      final next = _profile.copyWith(discoveryEnabled: false);
      setState(() => _profile = next);
      widget.localStore.writeJson('my_profile', next.toLocalJson());
    });
  }

  void _cancelAutoPause() {
    _autoPauseTimer?.cancel();
    _autoPauseTimer = null;
  }

  Future<void> _handlePeerAction(PeerConnectionAction action) async {
    final name = action.displayName.trim();
    if (name.isEmpty) return;
    final memberId = 'peer_${name.toLowerCase().replaceAll(' ', '_')}';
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
      await widget.networkRepository.receiveRequestAccepted(
        memberId,
        displayName: name,
        headline: action.headline,
        avatarUrl: avatar,
        ephemeralId: action.senderEphemeralId,
      );
      if (mounted) {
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
      final msgBody = action.body.trim();
      if (msgBody.isEmpty) return;
      try {
        await widget.networkRepository.receiveIncomingMessage(
          memberId: memberId,
          displayName: name,
          body: msgBody,
          headline: action.headline,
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
    await _loadRemoteProfile();
  }

  Future<void> _loadLocalProfile() async {
    final json = await widget.localStore.readJson('my_profile');
    if (json == null || !mounted) return;
    final loaded = UserProfile.fromLocalJson(json);
    if (loaded.id.isNotEmpty && loaded.id != widget.user.id) return;
    final resolved = loaded.displayName.trim().isEmpty
        ? loaded.copyWith(
            id: widget.user.id,
            displayName: widget.user.displayName,
          )
        : loaded.copyWith(id: widget.user.id);
    setState(() => _profile = resolved);
    if (resolved.discoveryEnabled) _scheduleAutoPause();
    try {
      await widget.bleService.updatePublicPreview(
        resolved.isPublic ? resolved.toBlePreview() : const {},
      );
    } catch (_) {}
    try {
      await widget.bleService.updateLocalAvatar(
        resolved.isPublic ? resolved.avatarUrl : null,
      );
    } catch (_) {}
    await widget.exploreRepository.updateMySkills(
      canTeach: resolved.skills,
      wantToLearn: resolved.wantedSkills,
    );
  }

  Future<void> _loadRemoteProfile() async {
    final sync = _profileSync;
    if (sync == null) return;
    final remote = await sync.fetchOwnProfile(
      widget.user.id,
      fallback: _profile,
    );
    if (remote == null || !mounted) return;
    setState(() => _profile = remote);
    widget.localStore.writeJson('my_profile', remote.toLocalJson());
    try {
      await widget.bleService.updatePublicPreview(
        remote.isPublic ? remote.toBlePreview() : const {},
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
      if (url != null) resolved = resolved.copyWith(avatarUrl: url);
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
      if (url != null) resolved = resolved.copyWith(coverUrl: url);
    }
    await sync.pushOwnProfile(resolved);
    if (mounted &&
        (resolved.avatarUrl != _profile.avatarUrl ||
            resolved.coverUrl != _profile.coverUrl)) {
      setState(() => _profile = resolved);
      widget.localStore.writeJson('my_profile', resolved.toLocalJson());
    }
  }

  void _updateProfile(UserProfile next) {
    final wasDiscoveryEnabled = _profile.discoveryEnabled;
    final prevAutoPauseHours = _profile.autoPauseHours;
    setState(() => _profile = next);
    widget.localStore.writeJson('my_profile', next.toLocalJson());
    _uploadAndSyncProfile(next);
    try {
      widget.bleService.updatePublicPreview(
        next.isPublic ? next.toBlePreview() : const {},
      );
    } catch (_) {}
    try {
      widget.bleService.updateLocalAvatar(
        next.isPublic ? next.avatarUrl : null,
      );
    } catch (_) {}
    widget.exploreRepository.updateMySkills(
      canTeach: next.skills,
      wantToLearn: next.wantedSkills,
    );
    if (wasDiscoveryEnabled && !next.discoveryEnabled) {
      _cancelAutoPause();
      try {
        widget.bleService.pauseDiscovery();
      } catch (_) {}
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
    if (_profile.discoveryEnabled == active) return;
    final next = _profile.copyWith(discoveryEnabled: active);
    setState(() => _profile = next);
    widget.localStore.writeJson('my_profile', next.toLocalJson());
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
        builder: (_) => PublicProfileScreen(profile: profile),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      NearbyScreen(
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
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          decoration: BoxDecoration(
            color: NexoraColors.bgSurface.withOpacity(0.95),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withOpacity(0.55),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.16),
                blurRadius: 16,
                offset: const Offset(0, 6),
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
