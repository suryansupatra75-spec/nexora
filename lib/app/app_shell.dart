import 'package:flutter/material.dart';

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
  }

  Future<void> _loadLocalProfile() async {
    final json = await widget.localStore.readJson('my_profile');
    if (json == null || !mounted) return;
    final loaded = UserProfile.fromLocalJson(json);
    if (loaded.displayName.trim().isNotEmpty) {
      setState(() => _profile = loaded);
      await widget.bleService.updatePublicPreview(loaded.toBlePreview());
    }
  }

  void _updateProfile(UserProfile next) {
    setState(() => _profile = next);
    widget.localStore.writeJson('my_profile', next.toLocalJson());
    widget.bleService.updatePublicPreview(next.toBlePreview());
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

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.radar_outlined),
            selectedIcon: Icon(Icons.radar_rounded),
            label: 'Nearby',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.hub_outlined),
            selectedIcon: Icon(Icons.hub_rounded),
            label: 'Network',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Messages',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
