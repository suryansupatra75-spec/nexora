import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/nearby/widgets/nearby_user_card.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/profile_posts.dart';
import 'package:nexora/features/profile/presentation/public_profile_screen.dart';

void main() {
  testWidgets('posts are visible only for accepted public profiles',
      (tester) async {
    Future<void> show(
      NearbyConnectionState state, {
      bool visible = true,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PublicProfileScreen(
            profile: UserProfile(
              id: 'peer',
              displayName: 'Devi',
              isPublic: visible,
            ),
            connectionState: state,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(NearbyConnectionState.none);
    expect(find.byType(ProfilePosts), findsNothing);
    await show(NearbyConnectionState.connected);
    expect(find.byType(ProfilePosts), findsOneWidget);
    expect(find.text('Posts need a linked online profile.'), findsOneWidget);
    await show(NearbyConnectionState.connected, visible: false);
    expect(find.byType(ProfilePosts), findsNothing);
  });
}
