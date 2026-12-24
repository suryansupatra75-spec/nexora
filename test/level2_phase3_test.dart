import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/auth/data/in_memory_auth_repository.dart';
import 'package:nexora/features/auth/domain/auth_models.dart';
import 'package:nexora/features/notifications/notifications_screen.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/settings_screen.dart';

void main() {
  testWidgets('NotificationsScreen shows honest empty state when empty', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: NotificationsScreen()),
    );

    expect(find.text('No notifications yet'), findsOneWidget);
  });

  testWidgets('NotificationsScreen marks unread item read', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationsScreen(
          initialNotifications: [
            AppNotificationItem(
              id: 'n1',
              category: NotificationCategory.connectionRequest,
              title: 'New request',
              body: 'Someone wants to connect',
              createdAt: DateTime.utc(2026, 12, 24),
            ),
          ],
        ),
      ),
    );

    expect(find.text('Mark all read'), findsOneWidget);
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(find.text('Mark all read'), findsNothing);
  });

  testWidgets('SettingsScreen renders account and privacy entries', (
    tester,
  ) async {
    final repo = InMemoryAuthRepository();
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          user: const AuthUser(
            id: 'u1',
            email: 'alex@nexora.test',
            displayName: 'Alex Rivera',
          ),
          profile: const UserProfile(id: 'u1', displayName: 'Alex Rivera'),
          onProfileChanged: (_) {},
          authRepository: repo,
        ),
      ),
    );

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Privacy & Discovery Settings'), findsOneWidget);
    expect(find.text('About NEXORA'), findsOneWidget);
    expect(find.text('Delete Account'), findsOneWidget);
  });
}
