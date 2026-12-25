import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/notifications/notifications_screen.dart';

void main() {
  testWidgets('NotificationsScreen shows inline Accept and Decline buttons', (
    tester,
  ) async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_sonam',
        displayName: 'Sonam',
        headline: 'Flutter Dev',
        ephemeralId: '1122334455667788',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: NotificationsScreen(networkRepository: repo)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sonam wants to connect'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    expect(repo.acceptedConnections.length, 1);
    expect(repo.unreadNotificationCount, 0);
    expect(find.text('Accept'), findsNothing);
  });
}
