import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/ble/ble_service.dart';
import 'package:nexora/core/storage/local_store.dart';
import 'package:nexora/features/network/data/hybrid_delivery.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';

class _Radio implements BleService {
  String outcome = 'delivered';
  int calls = 0;

  @override
  Future<String> sendPeerAction({
    required String targetEphemeralId,
    required String type,
    required String displayName,
    String headline = '',
    String handle = '',
    String body = '',
  }) async {
    calls++;
    return outcome;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  const peer = ConnectionMember(
    id: 'peer_alex',
    displayName: 'Alex',
    headline: '',
    ephemeralId: '0011223344556677',
    status: ConnectionStatus.accepted,
  );
  const me = UserProfile(id: 'me', displayName: 'Sam');
  test('failed sends retain retry status after restarting', () async {
    final store = InMemoryLocalStore();
    final repo = InMemoryNetworkRepository(
      initialMembers: [peer],
      localStore: store,
    );
    addTearDown(repo.dispose);
    await repo.restore();
    final msg = await repo.sendMessage(
      currentUserId: me.id,
      recipientId: peer.id,
      body: 'Try again',
    );
    repo.recordDelivery(msg.id, 'failed');
    final restored = InMemoryNetworkRepository(localStore: store);
    addTearDown(restored.dispose);
    await restored.restore();
    expect(restored.messagesWith(peer.id).single.delivery, 'failed');
  });

  test('BLE success skips REST and a failed BLE write falls back once',
      () async {
    final repo = InMemoryNetworkRepository(initialMembers: [peer]);
    addTearDown(repo.dispose);
    final radio = _Radio();
    var writes = 0;
    final msg = await repo.sendMessage(
      currentUserId: me.id,
      recipientId: peer.id,
      body: 'Hi!',
    );
    Future<String> send(DirectMessage message) => deliverMessage(
          message: message,
          member: peer,
          profile: me,
          ble: radio,
          onlineSender: (pending) async {
            expect(pending.id, message.id);
            writes++;
            return true;
          },
        );
    expect(await send(msg), 'delivered');
    expect(writes, 0);
    radio.outcome = 'peer_not_live';
    expect(await send(msg), 'delivered_online');
    expect(writes, 1);
    final attachment = await repo.sendMessage(
      currentUserId: me.id,
      recipientId: peer.id,
      body: 'nxfile:private',
    );
    expect(await send(attachment), 'delivered_online');
    expect(writes, 2);
    expect(radio.calls, 2);
  });

  test('fragmented offline chat preserves emoji and deduplicates retries',
      () async {
    final repo = InMemoryNetworkRepository(initialMembers: [peer]);
    addTearDown(repo.dispose);
    final original = DirectMessage(
      id: '34d0ae9d-ebf4-4305-a158-77b9bdb5b08c',
      senderId: peer.id,
      recipientId: me.id,
      createdAt: DateTime.utc(2026),
      body: List.filled(150, 'Hi 👋  你好\n').join().trim(),
    );
    final frames = messageFrames(original);
    expect(frames.length, greaterThan(1));
    final assembler = MessageAssembler();
    for (var attempt = 0; attempt < 2; attempt++) {
      for (final frame in frames.reversed) {
        expect(frame.body.length, lessThanOrEqualTo(220));
        final decoded = assembler.receive(peer.id, frame.header, frame.body);
        if (decoded == null) continue;
        await repo.receiveIncomingMessage(
          messageId: decoded.id,
          memberId: peer.id,
          displayName: peer.displayName,
          body: decoded.body,
        );
      }
    }
    expect(repo.messagesWith(peer.id).single.body, original.body);
    expect(repo.unreadCountFrom(peer.id), 1);
    await repo.receiveIncomingMessage(
      memberId: 'stranger',
      displayName: peer.displayName,
      body: 'Same display name, wrong sender',
    );
    expect(repo.unreadCountFrom(peer.id), 1);
  });
}
