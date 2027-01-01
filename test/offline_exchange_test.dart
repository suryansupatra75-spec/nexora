import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/storage/offline_bundle.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/network/presentation/offline_exchange.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';

void main() {
  const channel = MethodChannel('com.nexora.app/exchange');
  const me = UserProfile(id: 'me', displayName: 'Robin');
  const peer = ConnectionMember(
    id: '11111111-1111-4111-8111-111111111111',
    displayName: 'Sam',
    headline: '',
    status: ConnectionStatus.accepted,
  );

  for (final mode in ['send', 'receive', 'wrong account', 'blocked']) {
    testWidgets('Direct exchange requires review • $mode', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final repo = InMemoryNetworkRepository(initialMembers: const [peer]);
      addTearDown(repo.dispose);
      final calls = <String>[];
      var saved = false;
      final card = await OfflineBundle.create(
        UserProfile(
          id: mode == 'wrong account' ? 'other' : peer.id,
          displayName: peer.displayName,
        ),
        includePosts: false,
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'devices') {
          return [
            {'id': 'temporary-id', 'name': 'Sky'},
          ];
        }
        if (call.method == 'receive') return card;
        return true;
      });
      messenger.setMockMethodCallHandler(OfflineVault.channel, (call) async {
        calls.add(call.method);
        return true;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        messenger.setMockMethodCallHandler(OfflineVault.channel, null);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OfflineExchange(
              me: me,
              peer: peer,
              repository: repo,
              onSaved: () => saved = true,
            ),
          ),
        ),
      );

      Future<void> tap(String label) async {
        final button = find.text(label).last;
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tap('Exchange offline');
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tap('Sky');
      expect(calls, ['devices']);
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
      await tap('I checked with Sam that Sky is their phone');
      if (mode == 'send') {
        await tap('Review before sending');
        expect(calls, ['devices']);
        await tap('Send now');
        expect(calls, ['devices', 'send']);
        expect(saved, isFalse);
        return;
      }
      await tap('Receive');
      expect(calls, ['devices', 'receive']);
      if (mode == 'wrong account') {
        expect(find.textContaining('does not match'), findsOneWidget);
        expect(find.text('Save offline'), findsNothing);
      } else if (mode == 'blocked') {
        await repo.blockUser(peer.id);
        await tester.pumpAndSettle();
        expect(find.text('Save offline'), findsNothing);
        expect(calls, isNot(contains('write')));
      } else {
        await tap('Save offline');
        expect(calls, contains('write'));
        expect(saved, isTrue);
      }
    });
  }
}
