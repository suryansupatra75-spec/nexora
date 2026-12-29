import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';

void main() {
  test('enforces accept, messaging authorization, block, and report', () async {
    final repo = InMemoryNetworkRepository(
      initialMembers: const [
        ConnectionMember(
          id: 'member-1',
          displayName: 'Elena Vance',
          headline: 'Spatial UI Designer',
        ),
      ],
    );
    addTearDown(repo.dispose);

    // Cannot message before accepting request
    await expectLater(
      repo.sendMessage(
        currentUserId: 'me',
        recipientId: 'member-1',
        body: 'Hi there',
      ),
      throwsA(isA<NetworkFailure>()),
    );

    await repo.acceptRequest('member-1');
    expect(repo.acceptedConnections.length, 1);
    expect(repo.pendingRequests, isEmpty);

    // Messaging allowed after acceptance
    final sent = await repo.sendMessage(
      currentUserId: 'me',
      recipientId: 'member-1',
      body: 'Great meeting you!',
    );
    expect(sent.body, 'Great meeting you!');
    expect(repo.messagesWith('member-1').length, 1);

    // Report is stored safely
    await repo.reportUser(memberId: 'member-1', reason: 'Spam');
    expect(repo.reports.length, 1);

    // Blocking hides member and prevents messaging
    await repo.blockUser('member-1');
    expect(repo.acceptedConnections, isEmpty);
    expect(repo.messagesWith('member-1'), isEmpty);
    await expectLater(
      repo.sendMessage(
        currentUserId: 'me',
        recipientId: 'member-1',
        body: 'Should fail',
      ),
      throwsA(isA<NetworkFailure>()),
    );

    // Blocked users cannot receive outgoing connection requests
    await expectLater(
      repo.sendConnectionRequest(
        const ConnectionMember(
          id: 'member-1',
          displayName: 'Elena Vance',
          headline: 'Spatial UI Designer',
        ),
      ),
      throwsA(isA<NetworkFailure>()),
    );
  });

  test('sendConnectionRequest tracks outgoing pending and dedupes', () async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    expect(repo.statusForMember('peer-1'), isNull);
    const peer = ConnectionMember(
      id: 'peer-1',
      displayName: 'Sonam',
      headline: 'Flutter Developer',
      sharedInterest: 'AI',
    );
    await repo.sendConnectionRequest(peer);
    expect(repo.statusForMember('peer-1'), ConnectionStatus.pending);
    expect(repo.pendingRequests.length, 1);
    expect(repo.pendingRequests.first.isIncoming, isFalse);

    // Duplicate send is ignored cleanly
    await repo.sendConnectionRequest(peer);
    expect(repo.pendingRequests.length, 1);
  });

  test('mutual connect auto-accepts and emits notifications', () async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    // Side A taps Connect on Side B (outgoing pending)
    await repo.sendConnectionRequest(
      const ConnectionMember(
        id: 'peer_sonam',
        displayName: 'Sonam',
        headline: 'Flutter Dev',
        ephemeralId: '1111222233334444',
      ),
    );
    expect(repo.statusForMember('peer_sonam'), ConnectionStatus.pending);
    expect(repo.unreadNotificationCount, 0);

    // Side B also taps Connect -> incoming request arrives -> auto-accepted!
    final result = await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_sonam',
        displayName: 'Sonam',
        headline: 'Flutter Dev',
        ephemeralId: '1111222233334444',
      ),
    );
    expect(result, ConnectionStatus.accepted);
    expect(repo.acceptedConnections.length, 1);
    expect(repo.pendingRequests, isEmpty);
    expect(repo.unreadNotificationCount, 1);

    await repo.markAllNotificationsRead();
    expect(repo.unreadNotificationCount, 0);
  });

  test('incoming request creates unread notification and reply flow', () async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    final status = await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_alex',
        displayName: 'Alex',
        headline: 'Founder',
        ephemeralId: 'aaaabbbbccccdddd',
      ),
    );
    expect(status, ConnectionStatus.pending);
    expect(repo.pendingRequests.first.isIncoming, isTrue);
    expect(repo.unreadNotificationCount, 1);

    await repo.acceptRequest('peer_alex');
    expect(repo.acceptedConnections.length, 1);
  });

  test('decline records notification with memberId', () async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    await repo.sendConnectionRequest(
      const ConnectionMember(
        id: 'peer_maya',
        displayName: 'Maya',
        headline: 'Designer',
      ),
    );
    await repo.receiveRequestDeclined('peer_maya');
    expect(repo.unreadNotificationCount, 1);
    expect(
      repo.notifications.first.kind,
      NetworkNotificationKind.connectionDeclined,
    );
    expect(repo.notifications.first.memberId, 'peer_maya');
  });

  test('incoming message reconciles dropped acc on outgoing request', () async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    // Side A sent Connect to Side B, but `acc` packet was lost over BLE.
    await repo.sendConnectionRequest(
      const ConnectionMember(
        id: 'peer_sonam',
        displayName: 'Sonam',
        headline: 'Flutter Dev',
      ),
    );
    expect(repo.statusForMember('peer_sonam'), ConnectionStatus.pending);

    await repo.receiveIncomingMessage(
      memberId: 'peer_sonam',
      displayName: 'Sonam',
      body: 'Hey, I accepted!',
    );
    expect(repo.statusForMember('peer_sonam'), ConnectionStatus.accepted);
    expect(repo.messagesWith('peer_sonam').length, 1);
    expect(repo.messagesWith('peer_sonam').first.body, 'Hey, I accepted!');

    // Unknown strangers remain strictly rejected.
    await repo.receiveIncomingMessage(
      memberId: 'peer_stranger',
      displayName: 'Stranger',
      body: 'Spam',
    );
    expect(repo.messagesWith('peer_stranger'), isEmpty);
  });
}
