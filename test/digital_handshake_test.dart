import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/nearby/widgets/nearby_user_card.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';

void main() {
  const peer = ConnectionMember(id: 'p', displayName: 'Max', headline: '');

  test('Unsolicited or delayed replies cannot bypass mutual consent', () async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);
    await repo.receiveRequestAccepted(peer.id);
    expect(repo.memberById(peer.id), isNull);
    await repo.receiveIncomingRequest(peer);
    await repo.receiveRequestAccepted(peer.id);
    expect(repo.acceptedConnections, isEmpty);
    await repo.acceptRequest(peer.id);
    await repo.receiveRequestDeclined(peer.id);
    expect(repo.acceptedConnections.single.id, peer.id);
  });

  for (final incoming in [false, true]) {
    testWidgets('Handshake requires both confirmations, incoming=$incoming',
        (tester) async {
      final repo = InMemoryNetworkRepository();
      addTearDown(repo.dispose);
      if (incoming) await repo.receiveIncomingRequest(peer);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyUserCard(
              networkRepository: repo,
              profile: const UserProfile(id: 'p', displayName: 'Max'),
              connectionState: incoming
                  ? NearbyConnectionState.incoming
                  : NearbyConnectionState.none,
              onViewProfile: () {},
              onConnect: () => repo.sendConnectionRequest(peer),
              onDecline: () {},
            ),
          ),
        ),
      );
      await tester.tap(find.text(incoming ? 'Accept' : 'Handshake'));
      await tester.pumpAndSettle();
      expect(find.text('Digital handshake'), findsOneWidget);
      expect(repo.acceptedConnections, isEmpty);
      await tester.tap(
        find.text(incoming ? 'Confirm handshake' : 'Send handshake'),
      );
      await tester.pumpAndSettle();
      if (!incoming) {
        expect(repo.acceptedConnections, isEmpty);
        expect(find.textContaining('Waiting for a reply'), findsOneWidget);
        await repo.receiveRequestAccepted('p');
        await tester.pumpAndSettle();
      }
      expect(repo.acceptedConnections.single.id, 'p');
      expect(find.textContaining('Connected!'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Digital handshake'), findsNothing);
    });
  }
}
