import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/widgets/micro_motion.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/profile_identity.dart';

void main() {
  test('levels advance at accepted connection milestones', () {
    expect(
      [0, 1, 4, 5, 24, 25, 99, 100, 499, 500, 900].map(levelFor),
      [0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5],
    );
  });
  test('frame survives edits and local profile restoration', () {
    const user = UserProfile(id: 'u', displayName: 'Ada');
    final next = user.copyWith(avatarStyle: 'fire').copyWith(headline: 'Maker');
    expect(UserProfile.fromLocalJson(next.toLocalJson()).avatarStyle, 'fire');
    expect(UserProfile.fromLocalJson({'id': 'a'}).avatarStyle, 'plain');
  });
  testWidgets('each portrait style paints and respects reduced motion',
      (tester) async {
    for (final style in frames) {
      for (final reduced in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Scaffold(
                body: Center(
                  child: FramedPortrait(style: style, name: 'Sam'),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        if (reduced) await tester.pumpAndSettle();
      }
    }
  });
  testWidgets('badge opens progress and updates at the next milestone',
      (tester) async {
    Future<void> render(int n) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: ConnectionBadge(id: 'local', localCount: n)),
          ),
        );
    await render(4);
    await tester.tap(find.text('Lv 1 · First Link'));
    await tester.pumpAndSettle();
    expect(find.text('1 more to reach Connector.'), findsOneWidget);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    await render(5);
    await tester.pumpAndSettle();
    expect(find.text('Lv 2 · Connector'), findsOneWidget);
  });
  testWidgets('frame preview changes before applying', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Profile'))),
    );
    final result = chooseFrame(
      tester.element(find.text('Profile')),
      'plain',
      'Ada',
      null,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fire'));
    await tester.pump(const Duration(milliseconds: 220));
    final portrait = tester.widget<FramedPortrait>(find.byType(FramedPortrait));
    expect(portrait.style, 'fire');
    await tester.tap(find.text('Apply frame'));
    await tester.pumpAndSettle();
    expect(await result, 'fire');
  });
  testWidgets('long card copy expands and contracts', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            child: ExpandableCopy(
              text: List.filled(14, 'Details').join(' '),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Read more'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show less'));
    await tester.pumpAndSettle();
    expect(find.text('Read more'), findsOneWidget);
  });
}
