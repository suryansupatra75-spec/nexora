import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/messages/chat_screen.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';

void main() {
  const channel = MethodChannel('com.nexora.app/chat_files');
  const member = ConnectionMember(
    id: 'peer_ana',
    displayName: 'Ana',
    headline: '',
    status: ConnectionStatus.accepted,
  );
  late InMemoryNetworkRepository repo;
  late List<String> calls;
  bool? online;
  var failShare = false;

  Future<void> open(WidgetTester tester) async {
    repo = InMemoryNetworkRepository(initialMembers: [member]);
    addTearDown(repo.dispose);
    calls = [];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'internetAvailable') return online;
      if (failShare) throw PlatformException(code: 'unavailable');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: ChatScreen(
          member: member,
          currentUserId: 'me',
          networkRepository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> attach(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Attach photo or document'));
    await tester.pumpAndSettle();
  }

  testWidgets('offline opens local sharing without upload or chat entry',
      (tester) async {
    online = false;
    await open(tester);
    await tester.enterText(find.byType(TextField), 'draft');
    await attach(tester);
    expect(calls, ['internetAvailable', 'quickShare']);
    expect(find.text('Send online'), findsNothing);
    expect(repo.messagesWith(member.id), isEmpty);
    expect(find.text('draft'), findsOneWidget);
    online = true;
    await attach(tester);
    expect(find.text('Send online'), findsOneWidget);
    await tester.tap(find.text('Quick Share'));
    await tester.pumpAndSettle();
    expect(calls.last, 'quickShare');
    expect(calls.length, 4);
  });

  testWidgets('online files still require Supabase', (tester) async {
    online = true;
    await open(tester);
    await attach(tester);
    await tester.tap(find.text('Send online'));
    await tester.pumpAndSettle();
    expect(find.textContaining('confirmed connection'), findsOneWidget);
    expect(calls, ['internetAvailable']);
    expect(repo.messagesWith(member.id), isEmpty);
  });

  testWidgets('unknown network permits cancellation', (tester) async {
    online = null;
    await open(tester);
    await attach(tester);
    expect(find.text('Quick Share'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(calls, ['internetAvailable']);
    expect(find.text('Quick Share'), findsNothing);
  });

  testWidgets('failed nearby handoff never silently uploads a local file',
      (tester) async {
    online = false;
    failShare = true;
    await open(tester);
    await attach(tester);
    expect(find.textContaining('Could not open Android'), findsOneWidget);
    expect(calls, ['internetAvailable', 'quickShare']);
    expect(repo.messagesWith(member.id), isEmpty);
  });
}
