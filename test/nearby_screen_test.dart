import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/core/ble/ble_service.dart';
import 'package:nexora/features/nearby/nearby_screen.dart';
import 'package:nexora/features/nearby/widgets/living_radar_orbs.dart';
import 'package:nexora/features/nearby/widgets/nearby_user_card.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/profile_photo_view.dart';

class _ControllableBleService implements BleService {
  final controller = StreamController<NearbySignal>.broadcast();

  @override
  Future<DiscoveryState> getStatus() async => DiscoveryState.active;

  @override
  Future<DiscoveryState> startDiscovery({
    required String ephemeralId,
    Map<String, Object?>? publicPreview,
  }) async =>
      DiscoveryState.active;

  @override
  Future<DiscoveryState> pauseDiscovery() async => DiscoveryState.paused;

  @override
  Future<DiscoveryState> stopDiscovery() async => DiscoveryState.idle;

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> updatePublicPreview(Map<String, Object?> publicPreview) async {}

  @override
  Future<void> updateLocalAvatar(String? avatarPath) async {}

  @override
  Future<void> clearPeerAvatars() async {}

  @override
  Future<void> updateBlockedNames(List<String> names) async {}

  final List<({String target, String type})> sentActions = [];

  @override
  Future<String> sendPeerAction({
    required String targetEphemeralId,
    required String type,
    required String displayName,
    String headline = '',
    String handle = '',
    String body = '',
  }) async {
    sentActions.add((target: targetEphemeralId, type: type));
    return 'delivered';
  }

  @override
  Stream<NearbySignal> get nearbySignals => controller.stream;

  @override
  Stream<PeerConnectionAction> get peerActions => const Stream.empty();

  @override
  Stream<String> get navigationEvents => const Stream.empty();

  Future<void> dispose() => controller.close();
}

void main() {
  testWidgets('a delayed pre-connection photo reaches both radar and card',
      (tester) async {
    final ble = _ControllableBleService();
    addTearDown(ble.dispose);
    await tester.pumpWidget(MaterialApp(home: NearbyScreen(bleService: ble)));
    await tester.pump();
    for (final path in ['', '/tmp/nearby-thumbnail.webp']) {
      ble.controller.add(
        NearbySignal(
          ephemeralId: '1234567890abcdef',
          seenAt: DateTime.utc(2026),
          displayName: 'Dev',
          avatarPath: path,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final card = tester.widget<NearbyUserCard>(find.byType(NearbyUserCard));
      final radar =
          tester.widget<LivingRadarOrbs>(find.byType(LivingRadarOrbs));
      expect(card.connectionState, NearbyConnectionState.none);
      expect(card.profile.avatarUrl ?? '', path);
      expect(radar.signals.single.avatarPath, path);
    }
    final card = tester.widget<NearbyUserCard>(find.byType(NearbyUserCard));
    card.onViewProfile();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    ble.controller.add(
      NearbySignal(
        ephemeralId: '1234567890abcdef',
        seenAt: DateTime.utc(2026),
        displayName: 'Dev',
        avatarPath: '/tmp/new-photo.webp',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final avatar = tester.widget<ProfileAvatar>(find.byType(ProfileAvatar));
    expect(avatar.source, '/tmp/new-photo.webp');
  });

  testWidgets(
    'deduplicates nearby peer, filters chips, connects, and shows profile',
    (tester) async {
      final ble = _ControllableBleService();
      final network = InMemoryNetworkRepository();
      addTearDown(ble.dispose);
      addTearDown(network.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: NearbyScreen(
            bleService: ble,
            networkRepository: network,
            currentProfile: const UserProfile(
              id: 'me',
              displayName: 'Alex',
              interests: ['AI'],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Emit two rotating tokens for the same person ("sonam")
      ble.controller.add(
        NearbySignal(
          ephemeralId: '1111111111111111',
          seenAt: DateTime.utc(2026, 12, 25, 8, 38),
          displayName: 'sonam',
          headline: 'Old headline',
        ),
      );
      ble.controller.add(
        NearbySignal(
          ephemeralId: '2222222222222222',
          seenAt: DateTime.utc(2026, 12, 25, 8, 40),
          displayName: 'sonam',
          headline: 'Flutter Developer',
          bio: 'Shipping Android BLE apps.',
          roleLabel: 'Engineer',
          statusLabel: 'Online',
          availabilityTag: 'Open to collab',
          handle: 'sonam_dev',
          skills: const ['Flutter', 'Kotlin'],
          interests: const ['AI', 'Mobile'],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Deduplicated to a single card showing the newest headline
      expect(find.text('sonam'), findsOneWidget);
      expect(find.text('Flutter Developer'), findsOneWidget);
      expect(find.text('Old headline'), findsNothing);

      // Filter to Founders -> shows empty filter state with Show All
      await tester.scrollUntilVisible(
        find.text('Founders'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Founders'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('No matches for Founders'), findsOneWidget);
      await tester.tap(find.text('Show All'));
      await tester.pump(const Duration(milliseconds: 200));

      // Filter to Developers -> matches Flutter Developer
      await tester.tap(find.text('Developers'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('sonam'), findsOneWidget);

      // Scroll to card buttons, open PublicProfileScreen, and verify details
      await tester.scrollUntilVisible(
        find.text('View Profile'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('View Profile'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Flutter Developer'), findsOneWidget);
      expect(find.text('@sonam_dev'), findsOneWidget);
      expect(find.text('Open to collab'), findsOneWidget);
      expect(find.text('Engineer'), findsOneWidget);
      expect(find.text('Shipping Android BLE apps.'), findsOneWidget);

      // Tapping Connect inside PublicProfileScreen flips button to Pending
      await tester.tap(find.text('Connect'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Pending'), findsOneWidget);
      expect(network.pendingRequests.length, 1);

      // Scroll down to verify Skills and Interests render inside the ListView
      await tester.scrollUntilVisible(
        find.text('AI'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Flutter'), findsOneWidget);
      expect(find.text('AI'), findsOneWidget);

      // Back on NearbyScreen, card button is also Pending
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Pending'), findsOneWidget);
    },
  );
}
