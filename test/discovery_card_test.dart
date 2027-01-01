import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/features/nearby/discovery_card.dart';
import 'package:nexora/features/nearby/widgets/nearby_user_card.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';

void main() {
  const me = UserProfile(
    id: 'a',
    displayName: 'Sam',
    skills: ['Dart'],
    interests: ['Chess'],
    bio: 'Hi',
    headline: 'Engineer',
  );
  test('all identities respect private profiles and hidden bios', () {
    for (final kind in CardKind.values) {
      final card = DiscoveryCard(kind: kind, fields: const {'Bio'});
      expect(card.preview(me.copyWith(isPublic: false)), isEmpty);
      expect(card.preview(me.copyWith(showBio: false)), isNot(contains('bio')));
    }
  });
  test('custom introduction round trips without changing the main profile', () {
    const card = DiscoveryCard(
      kind: CardKind.custom,
      custom: 'Play chess?',
      fields: {'Interests'},
    );
    final data = DiscoveryCard.restore(card.toJson()).preview(me);
    expect(data['interests'], ['Chess']);
    expect(data['headline'], 'Play chess?');
    expect(data, isNot(contains('skills')));
    expect(data, isNot(contains('bio')));
    expect(me.headline, 'Engineer');
  });
  test('switching to a social card removes old skills and preserves photo', () {
    final now = DateTime.now();
    final old = NearbySignal(
      ephemeralId: 'k',
      seenAt: now,
      displayName: 'Sam',
      avatarPath: 'pic',
      skills: const ['Dart'],
    );
    final fresh = NearbySignal.fromMap({
      ...const DiscoveryCard(kind: CardKind.social).preview(me),
      'ephemeralId': 'k',
    });
    final merged = old.mergeWith(fresh);
    expect(merged.skills, isEmpty);
    expect(merged.avatarPath, 'pic');
    expect(merged.interests, ['Chess']);
  });
  testWidgets(
      'availability expires without another scan and is never saved to history',
      (tester) async {
    final now = DateTime.now();
    final signal = NearbySignal(
      ephemeralId: 'k',
      seenAt: now,
      displayName: 'Sam',
      openUntil: now.millisecondsSinceEpoch + 600000,
      openFor: 'Coffee',
    );
    expect(signal.openAt(now), 'Coffee');
    expect(signal.openAt(now.add(const Duration(minutes: 10))), isEmpty);
    expect(NearbySignal.fromMap(signal.toJson()).openFor, isEmpty);
    await tester.pumpWidget(MaterialApp(home: OpenStatus(signal: signal)));
    expect(find.text('Open · Coffee'), findsOneWidget);
    await tester.pump(const Duration(minutes: 10));
    expect(find.text('Open · Coffee'), findsNothing);
  });
  testWidgets('choose a card and preview the Bluetooth fields', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CardEditor(profile: me, card: DiscoveryCard()),
      ),
    );
    await tester.tap(find.text('Social'));
    await tester.pumpAndSettle();
    expect(find.text('Social card'), findsOneWidget);
    expect(find.text('Dart'), findsNothing);
    expect(find.text('Chess'), findsWidgets);
  });
}
