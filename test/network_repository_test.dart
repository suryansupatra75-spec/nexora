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
  });
}
