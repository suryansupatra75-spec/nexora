import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/storage/local_store.dart';
import 'package:nexora/features/explore/data/in_memory_explore_repository.dart';
import 'package:nexora/features/explore/domain/explore_models.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/profile/domain/profile_sections.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/privacy_settings_screen.dart';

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

  test(
    'explore repository supports CRUD, swap withdraw, sync, reset',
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

  test(
    'network repository handles unblock, msg, token update, reset, IDs',
    () async {
    final store = InMemoryLocalStore();
    final repo = InMemoryNetworkRepository(localStore: store);
    addTearDown(repo.dispose);

    const peer = ConnectionMember(
      id: 'peer_kenji',
      displayName: 'Kenji',
      headline: 'Rust Dev',
      ephemeralId: 'aaaaaaaaaaaaaaaa',
      status: ConnectionStatus.accepted,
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

  testWidgets(
    'PrivacySettingsScreen opens BlockedUsersScreen and unblocks',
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
}
