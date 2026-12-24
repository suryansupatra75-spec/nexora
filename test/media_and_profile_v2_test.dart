import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/media/media_picker_service.dart';
import 'package:nexora/features/auth/data/in_memory_auth_repository.dart';
import 'package:nexora/features/auth/domain/auth_models.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/profile_media_screen.dart';
import 'package:nexora/features/profile/profile_screen.dart';

void main() {
  group('UserProfile v2 helpers & serialization', () {
    test('effectiveHandle sanitizes handle and falls back safely', () {
      const explicit = UserProfile(
        id: 'u1',
        displayName: 'Alex Rivera',
        handle: '  @Alex.Dev!!  ',
      );
      expect(explicit.effectiveHandle, 'alex_dev');

      const fromName = UserProfile(
        id: 'u2',
        displayName: 'Elena Vance!',
      );
      expect(fromName.effectiveHandle, 'elena_vance');

      const fallback = UserProfile(
        id: 'u3',
        displayName: '   ',
        handle: '@@@',
      );
      expect(fallback.effectiveHandle, 'nexora_member');
    });

    test('completionPercent and nextMissingPrompt step accurately', () {
      const empty = UserProfile(id: 'u1', displayName: 'Alex');
      expect(empty.completionPercent, 0);
      expect(empty.nextMissingPrompt, 'Add photo');

      final withAvatar = empty.copyWith(avatarUrl: '/media/avatar.jpg');
      expect(withAvatar.completionPercent, 17);
      expect(withAvatar.nextMissingPrompt, 'Add headline');

      final withHeadline = withAvatar.copyWith(headline: 'Builder');
      expect(withHeadline.completionPercent, 33);
      expect(withHeadline.nextMissingPrompt, 'Add bio');

      final withBio = withHeadline.copyWith(bio: 'Shipping mobile apps.');
      expect(withBio.completionPercent, 50);
      expect(withBio.nextMissingPrompt, 'Add cover');

      final withCover = withBio.copyWith(coverUrl: '/media/cover.jpg');
      expect(withCover.completionPercent, 67);
      expect(withCover.nextMissingPrompt, 'Add gallery photo');

      final withGallery = withCover.copyWith(
        galleryPaths: const ['/media/g1.jpg'],
      );
      expect(withGallery.completionPercent, 83);
      expect(withGallery.nextMissingPrompt, 'Add 2+ skills');

      final complete = withGallery.copyWith(
        skills: const ['Flutter'],
        interests: const ['AI'],
      );
      expect(complete.completionPercent, 100);
      expect(complete.nextMissingPrompt, '');
    });

    test('toLocalJson and fromLocalJson roundtrip v2 fields', () {
      const original = UserProfile(
        id: 'u1',
        displayName: 'Alex Rivera',
        handle: 'alex_r',
        availabilityTag: 'Open to connect',
        headline: 'Mobile Engineer',
        bio: 'Building calm apps.',
        avatarUrl: '/media/a.jpg',
        coverUrl: '/media/c.jpg',
        galleryPaths: ['/media/g1.jpg', '/media/g2.jpg'],
        skills: ['Flutter', 'Kotlin'],
        interests: ['AI'],
      );

      final restored = UserProfile.fromLocalJson(original.toLocalJson());
      expect(restored.handle, 'alex_r');
      expect(restored.availabilityTag, 'Open to connect');
      expect(restored.galleryPaths, ['/media/g1.jpg', '/media/g2.jpg']);
      expect(restored.avatarUrl, '/media/a.jpg');
      expect(restored.coverUrl, '/media/c.jpg');
      expect(restored.skills, ['Flutter', 'Kotlin']);
      expect(restored.interests, ['AI']);

      final legacy = UserProfile.fromLocalJson(const {
        'id': 'u2',
        'displayName': 'Legacy User',
      });
      expect(legacy.handle, '');
      expect(legacy.availabilityTag, '');
      expect(legacy.galleryPaths, isEmpty);
    });
  });

  group('FakeMediaPickerService', () {
    test('supports pickImage, pickMultipleImages, deleteMedia, and errors',
        () async {
      final picker = FakeMediaPickerService(
        nextImage: '/media/single.jpg',
        nextImages: [
          '/media/1.jpg',
          '/media/2.jpg',
          '/media/3.jpg',
          '/media/4.jpg',
          '/media/5.jpg',
          '/media/6.jpg',
          '/media/7.jpg',
        ],
      );

      expect(await picker.pickImage(), '/media/single.jpg');
      expect(picker.pickImageCalls, 1);

      final capped = await picker.pickMultipleImages(maxCount: 9);
      expect(capped.length, MediaPickerService.maxGallerySelection);
      expect(picker.pickMultipleCalls, 1);

      final one = await picker.pickMultipleImages(maxCount: 0);
      expect(one.length, 1);

      expect(await picker.deleteMedia('   '), isFalse);
      expect(picker.deletedPaths, isEmpty);

      expect(await picker.deleteMedia(' /media/1.jpg '), isTrue);
      expect(picker.deletedPaths, ['/media/1.jpg']);

      picker.error = PlatformException(code: 'FILE_TOO_LARGE');
      await expectLater(picker.pickImage(), throwsA(isA<PlatformException>()));
      await expectLater(
        picker.pickMultipleImages(),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  testWidgets(
    'ProfileMediaScreen shows gallery counter, adds photos, has no URL inputs',
    (tester) async {
      final picker = FakeMediaPickerService(
        nextImages: ['/media/photo1.jpg', '/media/photo2.jpg'],
      );
      const profile = UserProfile(
        id: 'u1',
        displayName: 'Alex Rivera',
        handle: 'alex_r',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileMediaScreen(
            profile: profile,
            mediaPickerService: picker,
          ),
        ),
      );

      expect(find.byType(TextField), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('Gallery'), findsOneWidget);
      expect(find.text('0 / 6'), findsOneWidget);

      await tester.tap(find.text('Add Photos'));
      await tester.pumpAndSettle();

      expect(picker.pickMultipleCalls, 1);
      expect(find.text('2 / 6'), findsOneWidget);
    },
  );

  testWidgets(
    'ProfileMediaScreen shows friendly error banner on PlatformException',
    (tester) async {
      final picker = FakeMediaPickerService(
        error: PlatformException(code: 'FILE_TOO_LARGE'),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileMediaScreen(
            profile: const UserProfile(id: 'u1', displayName: 'Alex Rivera'),
            mediaPickerService: picker,
          ),
        ),
      );

      await tester.tap(find.text('Add Photos'));
      await tester.pumpAndSettle();

      expect(
        find.text('Image is too large. Max file size is 8 MB.'),
        findsOneWidget,
      );
      expect(find.text('0 / 6'), findsOneWidget);
    },
  );

  testWidgets(
    'ProfileScreen renders handle, completion meter, gallery, and actions',
    (tester) async {
      final authRepo = InMemoryAuthRepository();
      addTearDown(authRepo.dispose);

      const user = AuthUser(
        id: 'u1',
        email: 'alex@nexora.test',
        displayName: 'Alex Rivera',
      );
      const profile = UserProfile(
        id: 'u1',
        displayName: 'Alex Rivera',
        handle: 'alex_r',
        headline: 'Mobile Engineer',
        bio: 'Shipping privacy-first apps.',
        availabilityTag: 'Open to connect',
        galleryPaths: ['/media/g1.jpg'],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            authRepository: authRepo,
            user: user,
            profile: profile,
            onProfileChanged: (_) {},
            mediaPickerService: FakeMediaPickerService(),
          ),
        ),
      );

      expect(find.text('@alex_r'), findsWidgets);
      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('Profile 50% complete'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Photos'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Photos'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Discovery Privacy'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Discovery Privacy'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Sign Out'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Sign Out'), findsOneWidget);
    },
  );

  testWidgets('ProfileScreen hides completion meter when 100% complete', (
    tester,
  ) async {
    final authRepo = InMemoryAuthRepository();
    addTearDown(authRepo.dispose);

    const user = AuthUser(
      id: 'u1',
      email: 'alex@nexora.test',
      displayName: 'Alex Rivera',
    );
    const completeProfile = UserProfile(
      id: 'u1',
      displayName: 'Alex Rivera',
      headline: 'Mobile Engineer',
      bio: 'Shipping calm apps.',
      avatarUrl: '/media/avatar.jpg',
      coverUrl: '/media/cover.jpg',
      galleryPaths: ['/media/g1.jpg'],
      skills: ['Flutter'],
      interests: ['AI'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileScreen(
          authRepository: authRepo,
          user: user,
          profile: completeProfile,
          onProfileChanged: (_) {},
          mediaPickerService: FakeMediaPickerService(),
        ),
      ),
    );

    expect(find.textContaining('complete'), findsNothing);
    expect(find.text('Edit Profile'), findsOneWidget);
  });
}
