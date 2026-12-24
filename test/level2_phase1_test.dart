import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/validation/input_validators.dart';
import 'package:nexora/features/nearby/widgets/nearby_user_card.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/public_profile_screen.dart';

void main() {
  group('Level 2 validators', () {
    test('httpsUrl accepts https and rejects unsafe schemes', () {
      expect(InputValidators.httpsUrl('https://github.com/nexora'), isNull);
      expect(InputValidators.httpsUrl('http://github.com/nexora'), isNotNull);
      expect(InputValidators.httpsUrl('javascript:alert(1)'), isNotNull);
      expect(InputValidators.httpsUrl(''), isNotNull);
      expect(InputValidators.httpsUrl('', required: false), isNull);
    });

    test('imageUpload enforces format and max size', () {
      expect(
        InputValidators.imageUpload(fileName: 'avatar.jpg', sizeBytes: 1024),
        isNull,
      );
      expect(
        InputValidators.imageUpload(fileName: 'cover.PNG', sizeBytes: 2048),
        isNull,
      );
      expect(
        InputValidators.imageUpload(fileName: 'bad.svg', sizeBytes: 1024),
        isNotNull,
      );
      expect(
        InputValidators.imageUpload(
          fileName: 'huge.jpg',
          sizeBytes: 6 * 1024 * 1024,
        ),
        isNotNull,
      );
    });
  });

  test('publicSocialLinks hides private links and respects section toggle', () {
    const profile = UserProfile(
      id: 'u1',
      displayName: 'Alex Rivera',
      socialLinks: [
        SocialLink(
          id: 'l1',
          platform: SocialPlatform.github,
          label: 'GitHub',
          url: 'https://github.com/alex',
          isVisible: true,
        ),
        SocialLink(
          id: 'l2',
          platform: SocialPlatform.instagram,
          label: 'Private IG',
          url: 'https://instagram.com/alex',
          isVisible: false,
        ),
      ],
    );

    expect(profile.publicSocialLinks.length, 1);
    expect(profile.publicSocialLinks.first.label, 'GitHub');
    expect(profile.copyWith(showSocialLinks: false).publicSocialLinks, isEmpty);
  });

  testWidgets('NearbyUserCard opens PublicProfileScreen and hides raw tokens', (
    tester,
  ) async {
    var tapped = false;
    const profile = UserProfile(
      id: 'u2',
      displayName: 'Elena Vance',
      headline: 'Product Designer',
      bio: 'Designing spatial networking experiences.',
      skills: ['UI/UX', 'Figma', 'Flutter', 'ExtraSkill'],
      interests: ['AI', 'Design'],
      socialLinks: [
        SocialLink(
          id: 'l1',
          platform: SocialPlatform.github,
          label: 'GitHub',
          url: 'https://github.com/elena',
          isVisible: true,
        ),
        SocialLink(
          id: 'l2',
          platform: SocialPlatform.x,
          label: 'Hidden X',
          url: 'https://x.com/elena',
          isVisible: false,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyUserCard(
            profile: profile,
            sharedInterests: const ['AI'],
            onViewProfile: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Elena Vance'), findsOneWidget);
    expect(find.text('Product Designer'), findsOneWidget);
    expect(find.text('UI/UX'), findsOneWidget);
    expect(find.text('ExtraSkill'), findsNothing);

    await tester.tap(find.text('View Profile'));
    expect(tapped, isTrue);

    await tester.pumpWidget(
      const MaterialApp(home: PublicProfileScreen(profile: profile)),
    );
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('Hidden X'), findsNothing);
  });
}
