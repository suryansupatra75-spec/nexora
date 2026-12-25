import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/app/app.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/core/ble/ble_service.dart';
import 'package:nexora/core/storage/local_store.dart';
import 'package:nexora/features/auth/data/in_memory_auth_repository.dart';
import 'package:nexora/features/explore/data/in_memory_explore_repository.dart';
import 'package:nexora/features/explore/domain/explore_models.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';

class _TestBleService implements BleService {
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
  test('persists session without password and clears on delete', () async {
    final store = InMemoryLocalStore();
    final repo1 = InMemoryAuthRepository(localStore: store);
    addTearDown(repo1.dispose);

    final created = await repo1.signUp(
      displayName: 'Surya',
      email: 'surya@nexora.test',
      password: 'strong-password-1',
    );
    await store.writeJson('my_profile', {'displayName': 'Surya'});

    final savedSession =
        await store.readJson(InMemoryAuthRepository.sessionStorageKey);
    expect(savedSession?['email'], 'surya@nexora.test');
    expect(savedSession?.containsKey('password'), isFalse);

    // Cold restart restores session automatically
    final repo2 = InMemoryAuthRepository(localStore: store);
    addTearDown(repo2.dispose);
    final restored = await repo2.restoreSession();
    expect(restored?.id, created.id);
    expect(restored?.displayName, 'Surya');

    // Sign out clears session but keeps profile data
    await repo2.signOut();
    expect(
      await store.readJson(InMemoryAuthRepository.sessionStorageKey),
      isNull,
    );
    expect(await store.readJson('my_profile'), isNotNull);

    // Delete account clears session and local profile data
    await store.writeJson('network_state', {'members': []});
    await repo2.deleteAccount();
    expect(await store.readJson('my_profile'), isNull);
    expect(await store.readJson('network_state'), isNull);
  });

  test('UserProfile round-trips socialLinks in local JSON', () {
    const profile = UserProfile(
      id: 'u1',
      displayName: 'Surya',
      headline: 'Founder',
      socialLinks: [
        SocialLink(
          id: 's1',
          platform: SocialPlatform.github,
          label: 'GitHub',
          url: 'https://github.com/surya',
          isVisible: true,
          displayOrder: 0,
        ),
        SocialLink(
          id: 's2',
          platform: SocialPlatform.linkedin,
          label: 'LinkedIn',
          url: 'https://linkedin.com/in/surya',
          isVisible: false,
          displayOrder: 1,
        ),
      ],
    );

    final restored = UserProfile.fromLocalJson(profile.toLocalJson());
    expect(restored.socialLinks.length, 2);
    expect(restored.socialLinks.first.platform, SocialPlatform.github);
    expect(restored.socialLinks.last.isVisible, isFalse);
    expect(restored.publicSocialLinks.length, 1);
  });

  test('network and explore repos restore persisted state', () async {
    final store = InMemoryLocalStore();

    final net1 = InMemoryNetworkRepository(localStore: store);
    addTearDown(net1.dispose);
    await net1.sendConnectionRequest(
      const ConnectionMember(
        id: 'peer-1',
        displayName: 'Sonam',
        headline: 'Flutter Dev',
      ),
    );
    await net1.reportUser(memberId: 'peer-2', reason: 'Spam');

    final net2 = InMemoryNetworkRepository(localStore: store);
    addTearDown(net2.dispose);
    await net2.restore();
    expect(net2.statusForMember('peer-1'), ConnectionStatus.pending);
    expect(net2.reports.length, 1);

    final exp1 = InMemoryExploreRepository(localStore: store);
    addTearDown(exp1.dispose);
    final opp = await exp1.createOpportunity(
      authorId: 'other',
      authorName: 'Maya',
      kind: OpportunityKind.offer,
      category: 'Design',
      title: 'UI feedback session',
      description: 'Happy to review early mobile app screens.',
      tags: const ['UI', 'UX'],
      visibleNearby: true,
    );
    await exp1.toggleSaved(opp.id);
    await exp1.updateMySkills(
      canTeach: const ['Flutter'],
      wantToLearn: const ['Kotlin'],
    );

    final exp2 = InMemoryExploreRepository(localStore: store);
    addTearDown(exp2.dispose);
    await exp2.restore();
    expect(exp2.opportunities.length, 1);
    expect(exp2.savedOpportunityIds, contains(opp.id));
    expect(exp2.myTeachingSkills, ['Flutter']);
    expect(exp2.myLearningSkills, ['Kotlin']);
  });

  testWidgets('NexoraApp restores saved session on cold restart', (
    tester,
  ) async {
    final store = InMemoryLocalStore();
    await store.writeJson(InMemoryAuthRepository.sessionStorageKey, {
      'id': 'local-1',
      'email': 'surya@nexora.test',
      'displayName': 'Surya',
    });
    await store.writeJson('my_profile', {
      'id': 'local-1',
      'displayName': 'Surya',
      'headline': 'Building NEXORA',
    });

    await tester.pumpWidget(
      NexoraApp(bleService: _TestBleService(), localStore: store),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nearby'), findsOneWidget);
    expect(find.text('NEXORA'), findsOneWidget);
    expect(find.text('Get Started'), findsNothing);
  });
}
