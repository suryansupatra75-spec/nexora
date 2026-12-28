import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/core/ble/ble_service.dart';
import 'package:nexora/core/storage/local_store.dart';
import 'package:nexora/core/validation/input_validators.dart';
import 'package:nexora/features/explore/data/in_memory_explore_repository.dart';
import 'package:nexora/features/explore/domain/explore_models.dart';
import 'package:nexora/features/messages/messages_screen.dart';
import 'package:nexora/features/nearby/widgets/nearby_user_card.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/network/network_screen.dart';
import 'package:nexora/features/network/presentation/connection_details_screen.dart';
import 'package:nexora/features/profile/domain/profile_sections.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/blocked_users_screen.dart';
import 'package:nexora/features/profile/presentation/privacy_settings_screen.dart';
import 'package:nexora/features/profile/presentation/profile_photo_view.dart';
import 'package:nexora/features/profile/presentation/public_profile_screen.dart';

class _MsgBleService implements BleService {
  final List<({String target, String type, String body})> sentActions = [];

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
  }) async {
    sentActions.add((target: targetEphemeralId, type: type, body: body));
    return 'delivered';
  }

  @override
  Stream<NearbySignal> get nearbySignals => const Stream.empty();

  @override
  Stream<PeerConnectionAction> get peerActions => const Stream.empty();

  @override
  Stream<String> get navigationEvents => const Stream.empty();
}

void main() {
  test('profile entries round-trip JSON and toBlePreview respects privacy', () {
    const exp = ExperienceEntry(
      id: 'exp-1',
      title: 'Staff Engineer',
      organization: 'Nexora Labs',
      description: 'Built BLE radar.',
      startDate: '2024-01',
      isCurrent: true,
    );
    const edu = EducationEntry(
      id: 'edu-1',
      institution: 'State University',
      program: 'BSc CS',
      startYear: '2018',
      endYear: '2022',
    );
    const proj = ProjectEntry(
      id: 'proj-1',
      title: 'NearbyMesh',
      description: 'Offline discovery engine.',
      technologies: ['Flutter', 'Kotlin'],
      roleLabel: 'Creator',
      repoUrl: 'https://github.com/example/mesh',
      isPublic: true,
    );

    final expCopy = ExperienceEntry.fromJson(exp.toJson());
    expect(expCopy.title, 'Staff Engineer');
    expect(expCopy.isCurrent, isTrue);

    final eduCopy = EducationEntry.fromJson(edu.toJson());
    expect(eduCopy.institution, 'State University');
    expect(eduCopy.endYear, '2022');

    final projCopy = ProjectEntry.fromJson(proj.toJson());
    expect(projCopy.technologies, ['Flutter', 'Kotlin']);
    expect(projCopy.isPublic, isTrue);

    const profile = UserProfile(
      id: 'u1',
      displayName: 'Alex Rivera',
      headline: 'Flutter Dev',
      bio: 'Private bio text',
      showBio: false,
      isPublic: true,
      experiences: [exp],
      education: [edu],
      projects: [proj],
      wantedSkills: ['Rust'],
    );
    final restored = UserProfile.fromLocalJson(profile.toLocalJson());
    expect(restored.experiences.length, 1);
    expect(restored.education.length, 1);
    expect(restored.projects.length, 1);
    expect(restored.wantedSkills, ['Rust']);

    final noBioPreview = profile.toBlePreview();
    expect(noBioPreview.containsKey('bio'), isFalse);

    final privatePreview = profile.copyWith(isPublic: false).toBlePreview();
    expect(privatePreview, isEmpty);
  });

  test('explore repository supports CRUD, swap withdraw, sync, reset',
      () async {
    final store = InMemoryLocalStore();
    final repo = InMemoryExploreRepository(localStore: store);
    addTearDown(repo.dispose);

    final created = await repo.createOpportunity(
      authorId: 'u1',
      authorName: 'Alex',
      kind: OpportunityKind.need,
      category: 'Tech',
      title: 'Need Flutter dev',
      description: 'Looking for a collaborator on a BLE app.',
      tags: ['Flutter'],
      visibleNearby: true,
    );

    await repo.updateOpportunity(
      opportunityId: created.id,
      currentUserId: 'u1',
      kind: OpportunityKind.offer,
      category: 'AI',
      title: 'Offer AI mentoring',
      description: 'Happy to mentor engineers building agents.',
      tags: ['AI', 'Mentoring'],
      visibleNearby: false,
    );
    expect(repo.opportunities.first.title, 'Offer AI mentoring');
    expect(repo.opportunities.first.kind, OpportunityKind.offer);

    await repo.updateMySkills(
      canTeach: ['Flutter'],
      wantToLearn: ['Rust'],
    );
    repo.syncPeerProfiles(const [
      SkillExchangeProfile(
        userId: 'peer-1',
        displayName: 'Kenji',
        headline: 'Systems Dev',
        canTeach: ['Rust'],
        wantToLearn: ['Flutter'],
      ),
    ]);
    expect(repo.findComplementaryMatches().length, 1);
    await repo.requestSkillSwap('peer-1');
    expect(repo.requestedSwapPeerIds.contains('peer-1'), isTrue);
    await repo.withdrawSkillSwap('peer-1');
    expect(repo.requestedSwapPeerIds.contains('peer-1'), isFalse);

    await repo.deleteOpportunity(created.id, currentUserId: 'u1');
    expect(repo.opportunities, isEmpty);

    await repo.createOpportunity(
      authorId: 'u1',
      authorName: 'Alex',
      kind: OpportunityKind.offer,
      category: 'Tech',
      title: 'Another post',
      description: 'Testing reset clears in-memory state cleanly.',
      tags: ['Dart'],
      visibleNearby: true,
    );
    await repo.reset(clearStorage: true);
    expect(repo.opportunities, isEmpty);
  });

  test('network repository handles unblock, msg, token update, reset, IDs',
      () async {
    final store = InMemoryLocalStore();
    final repo = InMemoryNetworkRepository(localStore: store);
    addTearDown(repo.dispose);

    const peer = ConnectionMember(
      id: 'peer_kenji',
      displayName: 'Kenji',
      headline: 'Rust Dev',
      ephemeralId: 'aaaaaaaaaaaaaaaa',
    );
    await repo.receiveIncomingRequest(peer);
    await repo.acceptRequest('peer_kenji');

    await repo.updateMemberEphemeralId('Kenji', 'bbbbbbbbbbbbbbbb');
    expect(repo.memberById('peer_kenji')?.ephemeralId, 'bbbbbbbbbbbbbbbb');

    await repo.receiveIncomingMessage(
      memberId: 'peer_kenji',
      displayName: 'Kenji',
      body: 'Hello from BLE!',
    );
    expect(repo.unreadCountFrom('peer_kenji'), 1);

    for (var i = 0; i < 60; i++) {
      await repo.sendMessage(
        currentUserId: 'me',
        recipientId: 'peer_kenji',
        body: 'msg $i',
      );
    }

    final restored = InMemoryNetworkRepository(localStore: store);
    addTearDown(restored.dispose);
    await restored.restore();
    final afterRestore = await restored.sendMessage(
      currentUserId: 'me',
      recipientId: 'peer_kenji',
      body: 'after restore',
    );
    final ids = restored.messagesWith('peer_kenji').map((m) => m.id).toSet();
    expect(ids.length, restored.messagesWith('peer_kenji').length);
    expect(afterRestore.body, 'after restore');

    await restored.blockUser('peer_kenji');
    expect(restored.blockedUserIds.contains('peer_kenji'), isTrue);
    await restored.unblockUser('peer_kenji');
    expect(restored.blockedUserIds.contains('peer_kenji'), isFalse);

    await restored.reset();
    expect(restored.acceptedConnections, isEmpty);
    expect(restored.notifications, isEmpty);
  });

  testWidgets('PrivacySettingsScreen opens BlockedUsersScreen and unblocks',
      (tester) async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);
    await repo.blockUser('peer_blocked');

    await tester.pumpWidget(
      MaterialApp(
        home: PrivacySettingsScreen(
          profile: const UserProfile(id: 'u1', displayName: 'Alex'),
          onProfileChanged: (_) {},
          onDeleteAccount: () async {},
          networkRepository: repo,
        ),
      ),
    );

    final tile = find.text('Blocked Users');
    await tester.scrollUntilVisible(
      tile,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('1 account(s) blocked'), findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(find.text('Blocked Member'), findsOneWidget);
    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();

    expect(repo.blockedUserIds.contains('peer_blocked'), isFalse);
    expect(find.text('No blocked accounts'), findsOneWidget);
  });

  test('totalUnreadMessages and blockedMemberNames track state and persist',
      () async {
    final store = InMemoryLocalStore();
    final repo = InMemoryNetworkRepository(localStore: store);
    addTearDown(repo.dispose);

    const peer1 = ConnectionMember(
      id: 'peer_maya',
      displayName: 'Maya Lin',
      headline: 'Product Designer',
      ephemeralId: '1111111111111111',
    );
    const peer2 = ConnectionMember(
      id: 'peer_leo',
      displayName: 'Leo Park',
      headline: 'Backend Dev',
      ephemeralId: '2222222222222222',
    );
    await repo.receiveIncomingRequest(peer1);
    await repo.acceptRequest('peer_maya');
    await repo.receiveIncomingRequest(peer2);
    await repo.acceptRequest('peer_leo');

    await repo.receiveIncomingMessage(
      memberId: 'peer_maya',
      displayName: 'Maya Lin',
      body: 'Hey!',
    );
    await repo.receiveIncomingMessage(
      memberId: 'peer_leo',
      displayName: 'Leo Park',
      body: 'Yo!',
    );
    expect(repo.totalUnreadMessages, 2);

    await repo.markConversationRead('peer_maya');
    expect(repo.totalUnreadMessages, 1);

    await repo.blockUser('peer_leo');
    expect(repo.blockedMemberNames['peer_leo'], 'Leo Park');

    final restored = InMemoryNetworkRepository(localStore: store);
    addTearDown(restored.dispose);
    await restored.restore();
    expect(restored.blockedMemberNames['peer_leo'], 'Leo Park');

    await restored.unblockUser('peer_leo');
    expect(restored.blockedMemberNames.containsKey('peer_leo'), isFalse);

    await restored.blockUser('peer_maya');
    await restored.reset();
    expect(restored.blockedMemberNames, isEmpty);
  });

  test('explore repository persists and restores synced peerProfiles',
      () async {
    final store = InMemoryLocalStore();
    final repo = InMemoryExploreRepository(localStore: store);
    addTearDown(repo.dispose);

    await repo.updateMySkills(canTeach: ['Flutter'], wantToLearn: ['Rust']);
    repo.syncPeerProfiles(const [
      SkillExchangeProfile(
        userId: 'peer-2',
        displayName: 'Aria',
        headline: 'Rust Dev',
        canTeach: ['Rust'],
        wantToLearn: ['Flutter'],
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    final restored = InMemoryExploreRepository(localStore: store);
    addTearDown(restored.dispose);
    await restored.restore();
    expect(restored.findComplementaryMatches().length, 1);
    expect(restored.findComplementaryMatches().first.peer.displayName, 'Aria');
  });

  testWidgets('BlockedUsersScreen renders real name from blockedNames',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: BlockedUsersScreen(
          initialBlockedIds: {'peer_leo'},
          blockedNames: {'peer_leo': 'Leo Park'},
        ),
      ),
    );
    expect(find.text('Leo Park'), findsOneWidget);
  });

  testWidgets('MessagesScreen forwards bleService and profile to ChatScreen',
      (tester) async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);
    final ble = _MsgBleService();

    await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_maya',
        displayName: 'Maya Lin',
        headline: 'Designer',
        ephemeralId: 'aaaaaaaaaaaaaaaa',
      ),
    );
    await repo.acceptRequest('peer_maya');

    await tester.pumpWidget(
      MaterialApp(
        home: MessagesScreen(
          currentUserId: 'me',
          networkRepository: repo,
          bleService: ble,
          currentProfile: const UserProfile(id: 'me', displayName: 'Alex'),
        ),
      ),
    );
    await tester.tap(find.text('Maya Lin'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Hello Maya');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(ble.sentActions.length, 1);
    expect(ble.sentActions.first.type, 'msg');
    expect(ble.sentActions.first.body, 'Hello Maya');
  });

  test('UserProfile.fromLocalJson survives malformed types cleanly', () {
    final profile = UserProfile.fromLocalJson({
      'id': 42,
      'displayName': null,
      'isPublic': 'yes',
      'autoPauseHours': 3.7,
      'avatarUrl': 123,
      'experiences': [
        {'id': 'e1', 'title': 99, 'isCurrent': 'true'},
        'bad-entry',
      ],
      'education': [
        {'id': 'ed1', 'institution': null},
      ],
      'projects': [
        {'id': 'p1', 'title': 'Mesh', 'isPublic': 'no'},
      ],
    });
    expect(profile.id, isEmpty);
    expect(profile.displayName, isEmpty);
    expect(profile.isPublic, isTrue);
    expect(profile.autoPauseHours, 3);
    expect(profile.avatarUrl, isNull);
    expect(profile.experiences.length, 1);
    expect(profile.education.length, 1);
    expect(profile.projects.length, 1);
  });

  test('network guards block cleanup, duplicate names, and long reports',
      () async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_a',
        displayName: 'Sam Lee',
        headline: 'Dev',
        ephemeralId: '1111111111111111',
      ),
    );
    await repo.acceptRequest('peer_a');
    await repo.receiveIncomingMessage(
      memberId: 'peer_a',
      displayName: 'Sam Lee',
      body: 'Hi there',
    );
    await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_b',
        displayName: 'Sam Lee',
        headline: 'Designer',
        ephemeralId: '2222222222222222',
      ),
    );
    await repo.updateMemberEphemeralId('Sam Lee', '3333333333333333');
    expect(repo.memberById('peer_a')?.ephemeralId, '1111111111111111');
    expect(repo.memberById('peer_b')?.ephemeralId, '2222222222222222');

    await expectLater(
      repo.reportUser(
        memberId: 'peer_a',
        reason: 'Spam',
        details: 'x' * 501,
      ),
      throwsA(isA<NetworkFailure>()),
    );

    await repo.blockUser('peer_a');
    expect(repo.messagesWith('peer_a'), isEmpty);
    expect(
      repo.notifications.where((n) => n.memberId == 'peer_a'),
      isEmpty,
    );
  });

  test('explore late restore preserves unbookmark and ignores empty sync',
      () async {
    final store = InMemoryLocalStore();
    final seed = InMemoryExploreRepository(localStore: store);
    addTearDown(seed.dispose);
    final opp = await seed.createOpportunity(
      authorId: 'u1',
      authorName: 'Alex',
      kind: OpportunityKind.offer,
      category: 'Tech',
      title: 'Seed Post',
      description: 'Seeded opportunity for restore race test.',
      tags: ['Flutter'],
      visibleNearby: true,
    );
    await seed.toggleSaved(opp.id);
    seed.syncPeerProfiles(const [
      SkillExchangeProfile(
        userId: 'p1',
        displayName: 'Aria',
        headline: 'Rust Dev',
        canTeach: ['Rust'],
        wantToLearn: ['Flutter'],
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    final fresh = InMemoryExploreRepository(localStore: store);
    addTearDown(fresh.dispose);
    fresh.syncPeerProfiles(const []);
    await fresh.restore();
    expect(fresh.findComplementaryMatches().length, 0);
    await fresh.updateMySkills(canTeach: ['Flutter'], wantToLearn: ['Rust']);
    expect(fresh.findComplementaryMatches().length, 1);

    await fresh.toggleSaved(opp.id);
    expect(fresh.savedOpportunityIds.contains(opp.id), isFalse);
  });

  test('formatDateRange omits empty separators', () {
    expect(formatDateRange('2024', '', isCurrent: true), '2024 – Present');
    expect(formatDateRange('2024', ''), '2024');
    expect(formatDateRange('', ''), '');
  });

  test('InputValidators.imageUpload accepts 7 MB JPG and rejects 9 MB JPG', () {
    const sevenMb = 7 * 1024 * 1024;
    const nineMb = 9 * 1024 * 1024;
    expect(
      InputValidators.imageUpload(fileName: 'photo.jpg', sizeBytes: sevenMb),
      isNull,
    );
    expect(
      InputValidators.imageUpload(fileName: 'photo.jpg', sizeBytes: nineMb),
      isNotNull,
    );
  });

  testWidgets(
      'NetworkScreen request profile pops on Decline and replaces on Accept',
      (tester) async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);
    await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_nora',
        displayName: 'Nora Diaz',
        headline: 'Mobile Eng',
        ephemeralId: 'aaaaaaaaaaaaaaaa',
      ),
    );
    await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_omar',
        displayName: 'Omar Khan',
        headline: 'Product Lead',
        ephemeralId: 'bbbbbbbbbbbbbbbb',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: NetworkScreen(
          currentUserId: 'me',
          networkRepository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nora Diaz'));
    await tester.pumpAndSettle();
    expect(find.byType(PublicProfileScreen), findsOneWidget);
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    expect(find.byType(PublicProfileScreen), findsNothing);
    expect(repo.statusForMember('peer_nora'), ConnectionStatus.rejected);

    await tester.tap(find.text('Omar Khan'));
    await tester.pumpAndSettle();
    expect(find.byType(PublicProfileScreen), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.byType(PublicProfileScreen), findsNothing);
    expect(find.byType(ConnectionDetailsScreen), findsOneWidget);
  });

  test('network notifications stay newest-first and restore works after reset',
      () async {
    final store = InMemoryLocalStore();
    final seed = InMemoryNetworkRepository(localStore: store);
    addTearDown(seed.dispose);
    await seed.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_1',
        displayName: 'First',
        headline: 'Dev',
        ephemeralId: '1111111111111111',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await seed.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_2',
        displayName: 'Second',
        headline: 'Dev',
        ephemeralId: '2222222222222222',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    final fresh = InMemoryNetworkRepository(localStore: store);
    addTearDown(fresh.dispose);
    await fresh.restore();
    expect(fresh.notifications.length, 2);
    expect(
      fresh.notifications.first.createdAt
          .isAfter(fresh.notifications.last.createdAt),
      isTrue,
    );

    await fresh.reset();
    expect(fresh.notifications, isEmpty);
    await seed.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_3',
        displayName: 'Third',
        headline: 'Dev',
        ephemeralId: '3333333333333333',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    await fresh.restore();
    expect(fresh.memberById('peer_3'), isNotNull);
  });

  test('findComplementaryMatches excludes current user when excludeUserId set',
      () async {
    final repo = InMemoryExploreRepository();
    addTearDown(repo.dispose);
    await repo.updateMySkills(canTeach: ['Flutter'], wantToLearn: ['Rust']);
    repo.syncPeerProfiles(const [
      SkillExchangeProfile(
        userId: 'me',
        displayName: 'Self',
        headline: 'Dev',
        canTeach: ['Rust'],
        wantToLearn: ['Flutter'],
      ),
      SkillExchangeProfile(
        userId: 'peer_x',
        displayName: 'Alex',
        headline: 'Dev',
        canTeach: ['Rust'],
        wantToLearn: ['Flutter'],
      ),
    ]);
    final matches = repo.findComplementaryMatches(excludeUserId: 'me');
    expect(matches.length, 1);
    expect(matches.first.peer.userId, 'peer_x');
  });

  testWidgets('ProfilePhotoView handles http and uppercase HTTPS safely',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ProfilePhotoView(
                source: 'http://example.com/a.jpg',
                fallback: Text('fallback-http'),
              ),
              ProfilePhotoView(
                source: 'HTTPS://example.com/b.jpg',
                fallback: Text('fallback-https'),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('fallback-http'), findsOneWidget);
  });

  testWidgets('NearbyUserCard incoming shows Accept, Decline, and View Profile',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyUserCard(
            profile: const UserProfile(id: 'u2', displayName: 'Maya Lin'),
            connectionState: NearbyConnectionState.incoming,
            onViewProfile: () {},
            onConnect: () {},
            onDecline: () {},
          ),
        ),
      ),
    );
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
    expect(find.text('View Profile'), findsOneWidget);
  });
}
