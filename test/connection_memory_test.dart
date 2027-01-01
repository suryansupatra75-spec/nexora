import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/storage/local_store.dart';
import 'package:nexora/features/network/data/connection_memories.dart';
import 'package:nexora/features/network/presentation/connection_memory.dart';

void main() {
  test('private notes persist, preserve other notes and stay account-scoped',
      () async {
    final store = InMemoryLocalStore();
    final first = ConnectionMemories('a', store: store);
    final second = ConnectionMemories('b', store: store);
    final memory = ConnectionMemory(
      place: 'Library',
      discussion: 'Dart',
      promise: 'Send slides',
      followUp: DateTime(2027, 3, 4),
    );
    await first.save('peer', memory);
    await first.save('other', const ConnectionMemory(place: 'Lab'));
    expect(await second.read(), isEmpty);
    final restored =
        (await ConnectionMemories('a', store: store).read())['peer']!;
    expect(restored.toJson(), memory.toJson());
    expect(restored.isDue(DateTime(2027, 3, 3, 23)), isFalse);
    expect(restored.isDue(DateTime(2027, 3, 4)), isTrue);
    expect(restored.isDue(DateTime(2027, 3, 5)), isTrue);
    await first.save('peer', const ConnectionMemory(place: 'Cafe'));
    expect((await first.read())['peer']!.followUp, isNull);
    await first.save('peer', null);
    expect((await first.read()).keys, ['other']);
  });

  testWidgets('note is hidden until opened and deletion requires confirmation',
      (tester) async {
    final store = InMemoryLocalStore();
    await ConnectionMemories('a', store: store)
        .save('peer', const ConnectionMemory(place: 'Station'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConnectionMemoryCard(
            accountId: 'a',
            peerId: 'peer',
            store: store,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Station'), findsNothing);
    await tester.tap(find.text('Connection memory'));
    await tester.pumpAndSettle();
    expect(find.text('Station'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete note'));
    await tester.pumpAndSettle();
    expect(find.text('Delete private note?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Add a private note or follow-up'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
