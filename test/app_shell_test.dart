import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/app/app.dart';
import 'package:nexora/features/nearby/widgets/living_radar_orbs.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/core/ble/ble_service.dart';
import 'package:nexora/core/storage/local_store.dart';
import 'package:nexora/features/auth/data/in_memory_auth_repository.dart';
import 'package:nexora/features/auth/domain/auth_models.dart';

class _FakeBleService implements BleService {
  DiscoveryState _state = DiscoveryState.idle;
  bool emitOnStart = false;
  int statusChecks = 0;
  final _controller = StreamController<NearbySignal>.broadcast();

  @override
  Future<DiscoveryState> getStatus() async {
    statusChecks++;
    return _state;
  }

  @override
  Future<DiscoveryState> startDiscovery({
    required String ephemeralId,
    Map<String, Object?>? publicPreview,
  }) async {
    _state = DiscoveryState.active;
    if (emitOnStart) {
      _controller.add(
        NearbySignal(
          ephemeralId: '0011223344556677',
          displayName: 'Zara',
          seenAt: DateTime.utc(2026),
        ),
      );
      await Future<void>.value();
    }
    return _state;
  }

  @override
  Future<DiscoveryState> pauseDiscovery() async {
    _state = DiscoveryState.paused;
    return _state;
  }

  @override
  Future<DiscoveryState> stopDiscovery() async {
    _state = DiscoveryState.idle;
    return _state;
  }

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

  @override
  Future<String> sendPeerAction({
    required String targetEphemeralId,
    required String type,
    required String displayName,
    String headline = '',
    String handle = '',
    String body = '',
  }) async =>
      'delivered';

  @override
  Stream<NearbySignal> get nearbySignals => _controller.stream;

  @override
  Stream<PeerConnectionAction> get peerActions => const Stream.empty();

  @override
  Stream<String> get navigationEvents => const Stream.empty();
}

AuthRepository _authenticatedRepo() => InMemoryAuthRepository(
      initialUser: const AuthUser(
        id: 'test-user-1',
        email: 'member@nexora.test',
        displayName: 'Test Member',
      ),
    );

void main() {
  testWidgets(
      'appearance follows Android, overrides persist and all tabs stay usable',
      (tester) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    final store = InMemoryLocalStore();
    Future<void> launch() async {
      await tester.pumpWidget(
        NexoraApp(
          bleService: _FakeBleService(),
          localStore: store,
          authRepository: _authenticatedRepo(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(String label) async {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    Future<void> settings() async {
      await tap('Profile');
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
    }

    Brightness brightness() =>
        Theme.of(tester.element(find.byType(Scaffold).last)).brightness;
    await launch();
    expect(brightness(), Brightness.light);
    await settings();
    expect(find.text('Follow system'), findsOneWidget);
    await tap('Dark');
    expect(brightness(), Brightness.dark);
    expect((await store.readJson('appearance'))?['mode'], 'dark');
    await tester.pumpWidget(const SizedBox.shrink());
    await launch();
    expect(brightness(), Brightness.dark);
    for (final tab in ['Explore', 'Network', 'Messages', 'Nearby']) {
      await tap(tab);
      expect(brightness(), Brightness.dark);
      expect(tester.takeException(), isNull);
    }
    await settings();
    platform.platformBrightnessTestValue = Brightness.dark;
    await tap('Light');
    expect(brightness(), Brightness.light);
    await tap('Follow system');
    expect(brightness(), Brightness.dark);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.light);
    expect((await store.readJson('appearance'))?['mode'], 'system');
  });

  testWidgets('pulling down refreshes Nearby without enabling discovery', (
    tester,
  ) async {
    final ble = _FakeBleService();
    await tester.pumpWidget(
      NexoraApp(
        bleService: ble,
        localStore: InMemoryLocalStore(),
        authRepository: _authenticatedRepo(),
      ),
    );
    await tester.pumpAndSettle();
    final before = ble.statusChecks;
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(ble.statusChecks, greaterThan(before));
    expect(find.text('Discovery Off (Default)'), findsOneWidget);
  });

  testWidgets('renders 5-tab navigation shell with discovery OFF by default', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexoraApp(
        bleService: _FakeBleService(),
        localStore: InMemoryLocalStore(),
        authRepository: _authenticatedRepo(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('NEXORA'), findsOneWidget);
    expect(find.text('Discovery Off (Default)'), findsOneWidget);
    expect(find.text('Nearby'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Network'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets(
      'early BLE peer orbits on Nearby and resumes after switching tabs',
      (tester) async {
    final ble = _FakeBleService()..emitOnStart = true;
    await tester.pumpWidget(
      NexoraApp(
        bleService: ble,
        localStore: InMemoryLocalStore(),
        authRepository: _authenticatedRepo(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Discovery'));
    final peer = find.descendant(
      of: find.byType(LivingRadarOrbs),
      matching: find.text('Z'),
    );
    Future<void> checkMotion() async {
      await tester.pump();
      await tester.pump();
      final start = tester.getCenter(peer);
      await tester.pump(const Duration(seconds: 1));
      expect((tester.getCenter(peer) - start).distance, greaterThan(15));
    }

    await checkMotion();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nearby'));
    await checkMotion();
    await tester.tap(find.text('Pause Discovery'));
    await tester.pumpAndSettle();
    expect(peer, findsNothing);
  });

  testWidgets('Bluetooth controls move to Profile and still work',
      (tester) async {
    await tester.pumpWidget(
      NexoraApp(
        bleService: _FakeBleService(),
        localStore: InMemoryLocalStore(),
        authRepository: _authenticatedRepo(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('My profile'), findsNothing);
    expect(find.text('Open for 10 min'), findsNothing);
    await tester.tap(find.text('Start Discovery'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    final identities = find.text('Profile identities');
    await tester.dragUntilVisible(
      identities,
      find.byType(ListView).first,
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    await tester.tap(identities);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Social'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Use this card'),
      find.byType(ListView).first,
      const Offset(0, -140),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this card'));
    await tester.pumpAndSettle();
    expect(find.text('Social'), findsOneWidget);
    final availability = find.text('Open for 10 min');
    await tester.ensureVisible(availability);
    await tester.tap(availability);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End · Coffee'));
    await tester.pumpAndSettle();
    expect(availability, findsOneWidget);
  });

  testWidgets('toggles discovery start, pause, and stop', (tester) async {
    await tester.pumpWidget(
      NexoraApp(
        bleService: _FakeBleService(),
        localStore: InMemoryLocalStore(),
        authRepository: _authenticatedRepo(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start Discovery'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Discovery Active · BLE Nearby'), findsOneWidget);

    await tester.tap(find.text('Pause Discovery'));
    await tester.pumpAndSettle();
    expect(find.text('Discovery Paused'), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('Discovery Off (Default)'), findsOneWidget);
  });

  testWidgets('switches across all 5 tabs', (tester) async {
    await tester.pumpWidget(
      NexoraApp(
        bleService: _FakeBleService(),
        localStore: InMemoryLocalStore(),
        authRepository: _authenticatedRepo(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('No opportunities yet'), findsOneWidget);

    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    expect(find.text('No pending requests'), findsOneWidget);

    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    expect(find.text('No conversations yet'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Profile'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Discovery Privacy'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Discovery Privacy'), findsOneWidget);
  });
}
