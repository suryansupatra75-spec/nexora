import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/avatar_source.dart';
import 'package:nexora/core/ble/ble_models.dart';
import 'package:nexora/core/widgets/nexora_refresh.dart';
import 'package:nexora/features/nearby/widgets/living_radar_orbs.dart';

void main() {
  test('only the signed-in public avatar can become a BLE thumbnail', () {
    const endpoint = 'https://project.supabase.co';
    const path = '/storage/v1/object/public/profile-media/me/avatar.jpg?v=1';
    bool allowed(String url) => isOwnAvatarUri(Uri.parse(url), 'me', endpoint);
    expect(allowed('$endpoint$path'), isTrue);
    expect(allowed('https://other.test$path'), isFalse);
    expect(allowed('$endpoint${path.replaceFirst('/me/', '/them/')}'), isFalse);
    expect(
      allowed('$endpoint${path.replaceFirst('avatar', 'cover')}'),
      isFalse,
    );
  });

  testWidgets('orbs stay on the dial, keep their order and remain tappable',
      (tester) async {
    final people = [
      for (final id in ['A', 'B', 'C', 'D', 'E', 'F'])
        NearbySignal(
          ephemeralId: id,
          displayName: id,
          seenAt: DateTime.utc(2026),
        ),
    ];
    String? tapped;
    Future<void> render(List<NearbySignal> signals, {bool visible = true}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: LivingRadarOrbs(
                  isActive: true,
                  signals: signals,
                  isTabVisible: visible,
                  onSignalTap: (peer) => tapped = peer.ephemeralId,
                ),
              ),
            ),
          ),
        );
    await render(people);
    await tester.pump();
    Offset point(String name) => tester.getCenter(find.text(name));
    final center = tester.getCenter(find.byIcon(Icons.radar_rounded));
    final start = point('A');
    await tester.pump(const Duration(seconds: 3));
    final moved = point('A');
    expect(moved.dx, greaterThan(center.dx + 50));
    expect((moved - center).distance, closeTo((start - center).distance, .1));
    expect((moved - point('B')).distance, greaterThan(46));
    await render(people.reversed.toList());
    expect(point('A'), moved);
    await tester.tapAt(moved);
    expect(tapped, 'A');
    await render(people, visible: false);
    final frozen = point('A');
    await tester.pump(const Duration(seconds: 2));
    expect(point('A'), frozen);
    await render(people);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(point('A'), isNot(frozen));
  });

  testWidgets(
      'refresh remains visible during work and settles after completion',
      (tester) async {
    final pending = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NexoraRefresh(
            onRefresh: () => pending.future,
            child: ListView(physics: const AlwaysScrollableScrollPhysics()),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, 420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });
}
