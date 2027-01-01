import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/storage/local_store.dart';
import 'package:nexora/core/supabase/profile_portfolio.dart';
import 'package:nexora/core/widgets/nexora_logo.dart';
import 'package:nexora/features/auth/presentation/editorial_hero.dart';
import 'package:nexora/features/auth/presentation/onboarding_flow_screen.dart';
import 'package:nexora/features/profile/domain/profile_sections.dart';
import 'package:nexora/features/profile/domain/user_profile.dart';
import 'package:nexora/features/profile/presentation/edit_profile_screen.dart';
import 'package:nexora/features/profile/presentation/public_profile_screen.dart';

const owner = UserProfile(
  id: 'e7230755-f4e8-4bbd-ac93-69023a9f55ce',
  displayName: 'Dev',
  skills: ['Flutter'],
  wantedSkills: ['Rust'],
  socialLinks: [
    SocialLink(
      id: 'link-1',
      platform: SocialPlatform.github,
      label: 'Code',
      url: 'https://github.com/example',
    ),
    SocialLink(
      id: 'link-2',
      platform: SocialPlatform.website,
      label: 'Private',
      url: 'https://example.com',
      isVisible: false,
    ),
  ],
  projects: [
    ProjectEntry(
      id: 'proj-1',
      title: 'Signal',
      repoUrl: 'https://github.com/example/demo',
    ),
    ProjectEntry(id: 'proj-2', title: 'Confidential', isPublic: false),
  ],
  experiences: [
    ExperienceEntry(
      id: 'exp-1',
      title: 'Designer',
      organization: 'Studio',
      startDate: '2023',
    ),
  ],
  education: [
    EducationEntry(id: 'edu-1', institution: 'College', startYear: '2020'),
  ],
);

void main() {
  test('portfolio rows keep stable keys and round-trip every section', () {
    final rows = portfolioRows(owner);
    final profile = readPortfolio(owner, rows);
    expect(profile.education.single.startYear, '2020');
    expect(profile.experiences.single.startDate, '2023-01-01');
    expect(profile.publicProjects.single.title, 'Signal');
    expect(profile.publicSocialLinks.single.label, 'Code');
    expect(profile.wantedSkills, ['Rust']);
    expect(portfolioRows(profile), rows);
    expect(readPortfolio(owner, {}).projects, isEmpty);
    expect(profileDate('2024-02'), '2024-02-01');
    expect(() => profileDate('2024-02-31'), throwsFormatException);
    expect(profileStorageKey(owner.id), matches(RegExp(r'^[a-z0-9_]{1,40}$')));
  });

  testWidgets('portfolio hides private entries and respects switches',
      (tester) async {
    Future<void> render(UserProfile p) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ProfilePortfolio(profile: p),
              ),
            ),
          ),
        );
    await render(owner);
    for (final text in [
      'Code',
      'Designer',
      'College',
      'Signal',
      'Flutter',
      'Rust',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text('Private'), findsNothing);
    expect(find.text('Confidential'), findsNothing);
    await render(
      owner.copyWith(
        showExperience: false,
        showSocialLinks: false,
        showProjects: false,
      ),
    );
    for (final text in ['Code', 'Designer', 'College', 'Signal']) {
      expect(find.text(text), findsNothing);
    }
    await render(owner.copyWith(isPublic: false));
    expect(find.text('Flutter'), findsNothing);
  });

  testWidgets('swipe cannot skip onboarding and Next still works',
      (tester) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingFlowScreen(onComplete: () => completed = true),
      ),
    );
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    String art() =>
        tester.widget<EditorialHero>(find.byType(EditorialHero)).asset;
    expect(find.text('Discover People'), findsOneWidget);
    expect(art(), endsWith('_hero.jpg'));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Discover Opportunities'), findsOneWidget);
    expect(art(), endsWith('_exchange.jpg'));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Exchange Skills'), findsOneWidget);
    expect(art(), endsWith('_skills.jpg'));
    expect(completed, isFalse);
  });

  testWidgets('saving skills commits before the parent form closes',
      (tester) async {
    UserProfile? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: EditProfileScreen(
          profile: owner,
          onSectionSaved: (value) => saved = value,
        ),
      ),
    );
    await tester.ensureVisible(find.text('Skills & Interests'));
    await tester.tap(find.text('Skills & Interests'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Rust');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Rust').first);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved?.skills, contains('Rust'));
    expect(saved?.projects.length, 2);
  });

  testWidgets('logo exits and reduced motion skips the entrance',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: NexoraEntrance(child: SizedBox())));
    expect(find.byType(NexoraLogo), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(NexoraLogo), findsNothing);
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: NexoraEntrance(child: SizedBox()),
        ),
      ),
    );
    expect(find.byType(NexoraLogo), findsNothing);
  });
}
