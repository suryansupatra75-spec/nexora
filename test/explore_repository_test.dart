import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/supabase/supabase_explore_sync.dart';
import 'package:nexora/features/explore/data/in_memory_explore_repository.dart';
import 'package:nexora/features/explore/domain/explore_models.dart';

class _DelayedSync implements SupabaseExploreSync {
  final response = Completer<List<Opportunity>>();

  @override
  Future<List<Opportunity>> fetchActiveOpportunities() => response.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  test('reset discards a late Explore response from the previous session',
      () async {
    final sync = _DelayedSync();
    final repo = InMemoryExploreRepository(remoteSync: sync);
    addTearDown(repo.dispose);
    final pending = repo.hydrateRemote();
    await repo.reset();
    sync.response.complete([
      Opportunity(
        id: 'old',
        authorId: 'a',
        authorName: 'Alex',
        kind: OpportunityKind.offer,
        category: 'Tech',
        title: 'Flutter mentoring',
        description: 'Weekly mentoring',
        createdAt: DateTime.utc(2026),
      ),
    ]);
    await pending;
    expect(repo.opportunities, isEmpty);
  });

  test('validates opportunity creation and prevents self-interest', () async {
    final repo = InMemoryExploreRepository();
    addTearDown(repo.dispose);

    await expectLater(
      repo.createOpportunity(
        authorId: 'u1',
        authorName: 'Alex',
        kind: OpportunityKind.need,
        category: 'Tech',
        title: 'Hi',
        description: 'Valid long description.',
        tags: const [],
        visibleNearby: true,
      ),
      throwsA(isA<ExploreFailure>()),
    );

    final created = await repo.createOpportunity(
      authorId: 'u1',
      authorName: 'Alex',
      kind: OpportunityKind.need,
      category: 'AI',
      title: 'Need Rust mentor',
      description: 'Looking to trade Flutter UI reviews for Rust help.',
      tags: const ['Rust', 'Flutter'],
      visibleNearby: true,
    );

    await expectLater(
      repo.toggleInterest(currentUserId: 'u1', opportunityId: created.id),
      throwsA(isA<ExploreFailure>()),
    );

    await repo.toggleInterest(currentUserId: 'u2', opportunityId: created.id);
    expect(repo.expressedInterestIds.contains(created.id), isTrue);
  });

  test(
    'computes complementary skill matches and tracks swap requests',
    () async {
      final repo = InMemoryExploreRepository(
        initialTeachingSkills: const ['Flutter'],
        initialLearningSkills: const ['Rust'],
        peerProfiles: const [
          SkillExchangeProfile(
            userId: 'peer-1',
            displayName: 'Kenji',
            headline: 'Systems Engineer',
            canTeach: ['Rust'],
            wantToLearn: ['Flutter'],
          ),
        ],
      );
      addTearDown(repo.dispose);

      final matches = repo.findComplementaryMatches();
      expect(matches.length, 1);
      expect(matches.first.theyTeachYou, ['Rust']);
      expect(matches.first.youTeachThem, ['Flutter']);

      await repo.requestSkillSwap('peer-1');
      expect(repo.requestedSwapPeerIds.contains('peer-1'), isTrue);
    },
  );

  test('toggles saved opportunities and rejects unknown IDs', () async {
    final repo = InMemoryExploreRepository();
    addTearDown(repo.dispose);

    var notifications = 0;
    final sub = repo.changes.listen((_) => notifications++);
    addTearDown(sub.cancel);

    expect(repo.savedOpportunityIds, isEmpty);

    await expectLater(
      repo.toggleSaved('missing-id'),
      throwsA(isA<ExploreFailure>()),
    );

    final created = await repo.createOpportunity(
      authorId: 'u1',
      authorName: 'Alex',
      kind: OpportunityKind.offer,
      category: 'Design',
      title: 'UI critique session',
      description: 'Happy to review mobile flows for 30 minutes.',
      tags: const ['Design'],
      visibleNearby: true,
    );

    await repo.toggleSaved(created.id);
    expect(repo.savedOpportunityIds.contains(created.id), isTrue);

    await repo.toggleSaved(created.id);
    expect(repo.savedOpportunityIds.contains(created.id), isFalse);

    await Future<void>.delayed(Duration.zero);
    expect(notifications, greaterThanOrEqualTo(3));
  });
}
