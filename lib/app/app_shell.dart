import 'package:flutter/material.dart';

import '../core/ble/ble_service.dart';
import '../features/auth/domain/auth_models.dart';
import '../features/explore/domain/explore_models.dart';
import '../features/explore/explore_screen.dart';
import '../features/messages/messages_screen.dart';
import '../features/nearby/nearby_screen.dart';
import '../features/network/domain/network_models.dart';
import '../features/network/network_screen.dart';
import '../features/profile/profile_screen.dart';

/// Persistent 5-tab navigation shell matching docs/DESIGN.md.
class NexoraAppShell extends StatefulWidget {
  const NexoraAppShell({
    super.key,
    required this.bleService,
    required this.authRepository,
    required this.networkRepository,
    required this.exploreRepository,
    required this.user,
  });

  final BleService bleService;
  final AuthRepository authRepository;
  final NetworkRepository networkRepository;
  final ExploreRepository exploreRepository;
  final AuthUser user;

  @override
  State<NexoraAppShell> createState() => _NexoraAppShellState();
}

class _NexoraAppShellState extends State<NexoraAppShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      NearbyScreen(bleService: widget.bleService),
      ExploreScreen(
        currentUserId: widget.user.id,
        currentUserName: widget.user.displayName,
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
