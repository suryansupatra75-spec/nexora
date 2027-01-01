import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/explore/data/in_memory_explore_repository.dart';
import 'package:nexora/features/explore/data/team_board.dart';
import 'package:nexora/features/explore/domain/teams.dart';
import 'package:nexora/features/explore/presentation/team_finder_screen.dart';

class _Board extends TeamBoard {
  _Board(super.userId);
  Map<String, dynamic>? action;

  @override
  Future<void> act(Map<String, dynamic> params) async {
    action = params;
  }

  @override
  Future<List<Team>> load(int offset) async => [
        Team.fromJson({
          'id': 'team',
          'title': 'Studio',
          'name': 'Founder',
          'owner': 'host',
          'brief': 'We are building a video editor.',
          'roles': ['Producer', 'Engineer'],
          'filled': ['Producer'],
          'applications': [
            if (userId == 'host' || action != null)
              {
                'person': 'guest',
                'name': 'Candidate',
                'role': 'Engineer',
                'pitch': 'I build apps.',
                'status': 'pending',
              },
          ],
        }),
      ];
}

void main() {
  test('roles are unique, bounded and trimmed', () {
    expect(Team.parseRoles('Founder, Designer '), ['Founder', 'Designer']);
    expect(Team.parseRoles('Founder, founder'), isNull);
    expect(Team.parseRoles('Founder,'), isNull);
    expect(
      Team.parseRoles(List.generate(9, (i) => 'Role $i').join(',')),
      isNull,
    );
  });

  for (final user in ['guest', 'host']) {
    testWidgets('Team Finder actions for $user', (tester) async {
      final board = _Board(user);
      final repo = InMemoryExploreRepository();
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: TeamFinderScreen(userId: user, repository: repo, board: board),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Filled'), findsOneWidget);
      if (user == 'guest') {
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'I build apps.');
        await tester.tap(find.text('Send application'));
        await tester.pumpAndSettle();
        expect(board.action?['p_action'], 'apply');
        expect(board.action?['p_role'], 'Engineer');
        expect(find.text('Withdraw'), findsOneWidget);
      } else {
        expect(find.text('Apply'), findsNothing);
        await tester.ensureVisible(find.text('Accept'));
        await tester.tap(find.text('Accept'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(board.action?['p_action'], 'accept');
        expect(board.action?['p_person'], 'guest');
      }
    });
  }
}
