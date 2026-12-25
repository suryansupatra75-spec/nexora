import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/network/data/in_memory_network_repository.dart';
import 'package:nexora/features/network/domain/network_models.dart';
import 'package:nexora/features/network/network_screen.dart';
import 'package:nexora/features/notifications/notifications_screen.dart';

void main() {
  testWidgets(
    'NotificationsScreen accepts request, shows Connected, opens member',
    (tester) async {
      final repo = InMemoryNetworkRepository();
      addTearDown(repo.dispose);
      ConnectionMember? openedMember;

      await repo.receiveIncomingRequest(
        const ConnectionMember(
          id: 'peer_sonam',
          displayName: 'Sonam',
          headline: 'Flutter Dev',
          ephemeralId: '1122334455667788',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationsScreen(
            networkRepository: repo,
            onOpenMember: (member) => openedMember = member,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sonam wants to connect'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);

      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();

      expect(repo.acceptedConnections.length, 1);
      expect(repo.unreadNotificationCount, 1);
      expect(find.text('Connected'), findsWidgets);
      expect(find.text('View Profile'), findsWidgets);

      await tester.tap(find.text('View Profile').first);
      await tester.pumpAndSettle();
      expect(openedMember?.id, 'peer_sonam');
      expect(openedMember?.status, ConnectionStatus.accepted);
    },
  );

  testWidgets('NetworkScreen accept switches to Connections and shows user', (
    tester,
  ) async {
    final repo = InMemoryNetworkRepository();
    addTearDown(repo.dispose);

    await repo.receiveIncomingRequest(
      const ConnectionMember(
        id: 'peer_alex',
        displayName: 'Alex Rivera',
        headline: 'Mobile Builder',
        ephemeralId: 'aaaabbbbccccdddd',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: NetworkScreen(
          currentUserId: 'me',
          networkRepository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Requests (1)'), findsOneWidget);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    expect(find.text('Connections (1)'), findsOneWidget);
    expect(find.text('Alex Rivera'), findsOneWidget);
    expect(find.text('Connected with Alex Rivera!'), findsOneWidget);
  });
}
