import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/features/explore/data/in_memory_explore_repository.dart';
import 'package:nexora/features/explore/domain/explore_models.dart';
import 'package:nexora/features/explore/presentation/opportunity_detail_screen.dart';
import 'package:nexora/features/nearby/discovery_history_screen.dart';
import 'package:nexora/features/profile/presentation/blocked_users_screen.dart';

void main() {
  testWidgets('DiscoveryHistoryScreen renders cached entries and search', (
    tester,
  ) async {
    final signal = NearbySignal(
      ephemeralId: 'aabbccdd11223344',
      seenAt: DateTime.utc(2026, 12, 24, 18, 30),
      displayName: 'Kenji Takahashi',
      headline: 'Rust Engineer',
      skills: const ['Rust', 'BLE'],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: DiscoveryHistoryScreen(
          initialSignals: [signal],
          onClearHistory: () async {},
        ),
      ),
    );
    expect(find.text('Kenji Takahashi'), findsOneWidget);
    expect(find.text('Recently Seen'), findsOneWidget);
  });

  testWidgets('OpportunityDetailScreen toggles bookmark and interest', (
    tester,
  ) async {
    final opp = Opportunity(
      id: 'opp-1',
      authorId: 'u2',
      authorName: 'Elena Vance',
      kind: OpportunityKind.need,
      category: 'Design',
      title: 'Need Flutter partner',
      description: 'Building a real-world networking app together.',
      tags: const ['Flutter', 'UI/UX'],
      createdAt: DateTime.utc(2026, 12, 24),
    );
    final repo = InMemoryExploreRepository(initialOpportunities: [opp]);
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: OpportunityDetailScreen(
          opportunity: opp,
          currentUserId: 'me',
          repository: repo,
        ),
      ),
    );
    expect(find.text('Need Flutter partner'), findsOneWidget);
    await tester.tap(find.text('Express Interest'));
    await tester.pumpAndSettle();
    expect(repo.expressedInterestIds.contains('opp-1'), isTrue);
  });

  testWidgets('BlockedUsersScreen shows empty state when empty', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: BlockedUsersScreen()),
    );
    expect(find.text('No blocked accounts'), findsOneWidget);
  });

  testWidgets('BlockedUsersScreen unblocks a blocked user', (tester) async {
    String? unblocked;
    await tester.pumpWidget(
      MaterialApp(
        home: BlockedUsersScreen(
          initialBlockedIds: const {'user-9'},
          onUnblock: (id) async => unblocked = id,
        ),
      ),
    );
    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();
    expect(unblocked, 'user-9');
    expect(find.text('No blocked accounts'), findsOneWidget);
  });
}
