import 'dart:async';

import 'package:flutter/material.dart';

import '../core/ble/ble_models.dart';
import '../core/ble/ble_service.dart';
import '../core/media/media_picker_service.dart';
import '../core/storage/local_store.dart';
import '../features/auth/domain/auth_models.dart';
import '../features/explore/domain/explore_models.dart';
import '../features/explore/explore_screen.dart';
import '../features/messages/messages_screen.dart';
import '../features/nearby/nearby_screen.dart';
import '../features/network/domain/network_models.dart';
import '../features/network/network_screen.dart';
import '../features/profile/domain/user_profile.dart';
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
  late UserProfile _profile;
  late final MediaPickerService _mediaPickerService;
  StreamSubscription<PeerConnectionAction>? _peerActionSub;
  StreamSubscription<void>? _networkSub;

  @override
  void initState() {
    super.initState();
    _mediaPickerService =
        widget.mediaPickerService ?? MethodChannelMediaPickerService();
    _profile = UserProfile(
      id: widget.user.id,
      displayName: widget.user.displayName,
    );
    _loadLocalProfile();
    _peerActionSub = widget.bleService.peerActions.listen(_handlePeerAction);
    _networkSub = widget.networkRepository.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _peerActionSub?.cancel();
    _networkSub?.cancel();
    super.dispose();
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('You and $name are now connected!')),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$name sent you a connection request'),
            action: SnackBarAction(
              label: 'View',
              onPressed: () {
                if (mounted) setState(() => _selectedIndex = 2);
              },
            ),
          ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$name accepted your connection request!')),
        );
      }
    } else if (action.type == 'dec') {
      await widget.networkRepository.receiveRequestDeclined(memberId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$name declined your connection request')),
        );
      }
    }
  }

  Future<void> _loadLocalProfile() async {
    final json = await widget.localStore.readJson('my_profile');
    if (json == null || !mounted) return;
    final loaded = UserProfile.fromLocalJson(json);
    if (loaded.displayName.trim().isNotEmpty) {
      setState(() => _profile = loaded);
      await widget.bleService.updatePublicPreview(loaded.toBlePreview());
      await widget.bleService.updateLocalAvatar(loaded.avatarUrl);
    }
  }

  void _updateProfile(UserProfile next) {
    setState(() => _profile = next);
    widget.localStore.writeJson('my_profile', next.toLocalJson());
    widget.bleService.updatePublicPreview(next.toBlePreview());
    widget.bleService.updateLocalAvatar(next.avatarUrl);
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      NearbyScreen(
        bleService: widget.bleService,
        localStore: widget.localStore,
        currentProfile: _profile,
        networkRepository: widget.networkRepository,
      ),
      ExploreScreen(
        currentUserId: widget.user.id,
        currentUserName: _profile.displayName,
        exploreRepository: widget.exploreRepository,
      ),
      NetworkScreen(
        currentUserId: widget.user.id,
        networkRepository: widget.networkRepository,
        bleService: widget.bleService,
        currentProfile: _profile,
      ),
      MessagesScreen(
        currentUserId: widget.user.id,
        networkRepository: widget.networkRepository,
      ),
      ProfileScreen(
        authRepository: widget.authRepository,
        user: widget.user,
        profile: _profile,
        onProfileChanged: _updateProfile,
        mediaPickerService: _mediaPickerService,
      ),
    ];

    final incomingCount = widget.networkRepository.pendingRequests
        .where((m) => m.isIncoming)
        .length;

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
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
          const NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Messages',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
