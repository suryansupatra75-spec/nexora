import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/app/app.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/core/ble/ble_service.dart';
import 'package:nexora/core/storage/local_store.dart';
import 'package:nexora/features/auth/data/in_memory_auth_repository.dart';
import 'package:nexora/features/auth/domain/auth_models.dart';

class _IdleBleService implements BleService {
  final _controller = StreamController<NearbySignal>.broadcast();

  @override
  Future<DiscoveryState> getStatus() async => DiscoveryState.idle;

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

void main() {
  testWidgets('unauthenticated user lands on Welcome screen', (tester) async {
    final repo = InMemoryAuthRepository();
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      NexoraApp(
        bleService: _IdleBleService(),
        localStore: InMemoryLocalStore(),
        authRepository: repo,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('NEARBY?'), findsAtLeastNWidgets(1));
    expect(find.text('MEET'), findsOneWidget);
    expect(find.text('REAL.'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Discovery is always OFF by default.'), findsOneWidget);
  });

  test(
    'in-memory auth repository enforces signup, login, and deletion',
    () async {
      final repo = InMemoryAuthRepository();
      addTearDown(repo.dispose);

      final created = await repo.signUp(
        displayName: 'Alex Rivera',
        email: 'alex@nexora.test',
        password: 'password123',
      );
      expect(repo.currentUser?.id, created.id);

      await expectLater(
        repo.signUp(
          displayName: 'Duplicate',
          email: 'alex@nexora.test',
          password: 'password123',
        ),
        throwsA(isA<AuthFailure>()),
      );

      await repo.signOut();
      expect(repo.currentUser, isNull);

      await expectLater(
        repo.signIn(email: 'alex@nexora.test', password: 'wrong'),
        throwsA(isA<AuthFailure>()),
      );

      final signedIn = await repo.signIn(
        email: 'alex@nexora.test',
        password: 'password123',
      );
      expect(signedIn.id, created.id);

      await repo.deleteAccount();
      expect(repo.currentUser, isNull);

      await expectLater(
        repo.signIn(email: 'alex@nexora.test', password: 'password123'),
        throwsA(isA<AuthFailure>()),
      );
    },
  );
}
