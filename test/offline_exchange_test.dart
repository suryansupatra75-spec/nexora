import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/storage/offline_bundle.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/network/presentation/offline_exchange.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/profile_posts.dart';

void main() {
  testWidgets('Synced posts open without a cloud session', (tester) async {
    final image = base64Decode(
      'R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfilePosts(author: 'nearby', nearbyPhotos: [image]),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Synced nearby'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byTooltip('Delete photo post'), findsNothing);
    await tester.tap(find.byType(Image));
    await tester.pump();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  const channel = MethodChannel('com.nexora.app/exchange');
  const ble = MethodChannel('com.nexora.app/ble');
  const me = UserProfile(id: 'me', displayName: 'Robin');
  const peer = ConnectionMember(
    id: '11111111-1111-4111-8111-111111111111',
    displayName: 'Sam',
    headline: '',
    ephemeralId: 'ab01ab01ab01ab01',
  );
  for (final mode in [
    'accept',
    'outgoing',
    'crossed',
    'wrong account',
    'blocked',
    'private',
    'cancel',
    'old connection',
  ]) {
    testWidgets('AutoSync handshake · $mode', (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final repo = InMemoryNetworkRepository(
        initialMembers: mode == 'old connection'
            ? [peer.copyWith(status: ConnectionStatus.accepted)]
            : null,
      );
      late MethodCall request;
      final calls = <String>[];
      final files = <String, Uint8List>{};
      final photo = Uint8List.fromList([255, 216, 255, 217]);
      final result = Completer<Uint8List>();
      final data = OfflineVault.encode({
        'version': 1,
        'profile': sharedFields(
          UserProfile(
            id: mode == 'wrong account' ? 'other' : peer.id,
            displayName: 'Sam',
          ),
        ),
        'avatar': base64Encode(photo),
        'photos': [base64Encode(photo)],
      });
      files['${OfflineVault.prefix('me', 'me')}posts'] = OfflineVault.encode({
        'saved': DateTime.now().millisecondsSinceEpoch,
        'images': {'post': base64Encode(photo)},
      });
      messenger.setMockMethodCallHandler(OfflineVault.channel, (call) async {
        final args = call.arguments as Map;
        if (call.method == 'thumbnail') return args['bytes'];
        if (call.method == 'read') return files[args['key']];
        if (call.method == 'write') {
          files[args['key'] as String] = args['bytes'] as Uint8List;
        }
        return true;
      });
      messenger.setMockMethodCallHandler(ble, (call) async => photo);
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'cancel') return true;
        request = call;
        if (mode == 'cancel') throw PlatformException(code: 'cancelled');
        return result.future;
      });
      final sync = NearbyAutoSync(
        repo,
        () => me.copyWith(isPublic: mode != 'private'),
        (_) {},
      );
      addTearDown(() {
        sync.dispose();
        repo.dispose();
        for (final c in [channel, ble, OfflineVault.channel]) {
          messenger.setMockMethodCallHandler(c, null);
        }
      });
      if (mode == 'outgoing' || mode == 'crossed') {
        await repo.sendConnectionRequest(peer);
        expect(calls, isEmpty);
        if (mode == 'outgoing') {
          await repo.receiveRequestAccepted(
            peer.id,
            displayName: 'Sam',
            ephemeralId: peer.ephemeralId,
          );
        } else {
          await repo.receiveIncomingRequest(peer);
        }
      } else if (mode != 'old connection') {
        await repo.receiveIncomingRequest(peer);
        expect(calls, isEmpty);
        await repo.acceptRequest(peer.id);
      }
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      if (mode == 'private' || mode == 'old connection') {
        expect(calls, isEmpty);
        return;
      }
      expect(calls, ['sync']);
      expect(request.arguments['peer'], peer.ephemeralId);
      final outgoing =
          OfflineBundle.decode(request.arguments['bytes'] as Uint8List);
      expect(outgoing.photos.single, photo);
      expect(outgoing.avatar, photo);
      if (mode == 'blocked') {
        await repo.blockUser(peer.id);
        await tester.pump();
        expect(calls, ['sync', 'cancel']);
      }
      result.complete(data);
      await tester.pump();
      await repo.receiveRequestAccepted(
        peer.id,
        displayName: 'Sam',
        ephemeralId: peer.ephemeralId,
      );
      await tester.pump(const Duration(seconds: 2));
      expect(calls.where((s) => s == 'sync'), hasLength(1));
      final saved = await OfflineBundle.load('me', peer.id);
      if (['wrong account', 'blocked', 'cancel'].contains(mode)) {
        expect(saved, isNull);
      } else {
        expect(saved?.photos.single, photo);
        expect(saved?.forPeer(peer.id).avatarUrl, startsWith('snapshot:'));
      }
    });
  }
}
