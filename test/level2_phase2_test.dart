import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/network/presentation/connection_details_screen.dart';
import 'package:nexora/features/profile/presentation/skills_interests_screen.dart';

void main() {
  testWidgets('SkillsInterestsScreen filters and toggles skills', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SkillsInterestsScreen(initialOffered: ['Flutter']),
      ),
    );

    expect(find.text('Skills Offered'), findsOneWidget);
    expect(find.text('Skills Wanted'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Rust');
    await tester.pumpAndSettle();

    final offeredRust = find.widgetWithText(FilterChip, 'Rust').first;
    await tester.tap(offeredRust);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(offeredRust).selected, isTrue);

    await tester.scrollUntilVisible(
      find.text('Interests'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Interests'), findsOneWidget);
  });

  testWidgets('ConnectionDetailsScreen renders member and actions', (
    tester,
  ) async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    const member = ConnectionMember(
      id: 'm1',
      displayName: 'Kenji Takahashi',
      headline: 'Rust Systems Engineer',
      sharedInterest: 'AI Agents',
      status: ConnectionStatus.accepted,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ConnectionDetailsScreen(
          member: member,
          currentUserId: 'me',
          networkRepository: repo,
        ),
      ),
    );

    expect(find.text('Kenji Takahashi'), findsOneWidget);
    expect(find.text('Message'), findsOneWidget);
    expect(find.text('View Profile'), findsOneWidget);
    expect(find.text('Block or Report'), findsOneWidget);
  });
}
