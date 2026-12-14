import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dart_application/app/destinations.dart';
import 'package:dart_application/features/projects/data/prototype_project_store.dart';
import 'package:dart_application/features/projects/application/project_documentation_providers.dart';
import 'package:dart_application/features/projects/domain/project_media_store.dart';
import 'package:dart_application/models/project.dart';
import 'package:dart_application/widgets/onboarding/onboarding_template.dart';
import 'package:dart_application/widgets/project_card.dart';

import 'support/test_app.dart';

Widget _dashboardApp({
  void Function(PrototypeProjectStore)? arrangeProjects,
  PickProjectImage? pickImage,
}) => testApp(
  initialLocation: AppRoute.home.path,
  signedIn: true,
  arrangeProjects: arrangeProjects,
  pickImage: pickImage,
);

Project _projectFixture({
  required String id,
  required String title,
  required String category,
  required List<String> materials,
}) => Project(
  id: id,
  title: title,
  description: 'Use everyday materials to build a reusable project.',
  category: category,
  materials: materials,
  tools: const [],
  steps: const [],
  difficulty: 'Easy',
  estimatedTime: '30 min',
  icon: Icons.recycling_rounded,
  iconBackground: Colors.white,
);

Future<void> _pumpUpcycleApp(WidgetTester tester) async {
  await tester.pumpWidget(testApp());
  await tester.pump(const Duration(milliseconds: 1100));
  await tester.pumpAndSettle();
}

Finder _formEditor(int index) => find.descendant(
  of: find.byType(TextFormField).at(index),
  matching: find.byType(EditableText),
);

void main() {
  testWidgets('splash shows the brand and transitions to onboarding', (
    tester,
  ) async {
    await tester.pumpWidget(testApp());

    expect(find.text('Upcycle Project Tracker'), findsOneWidget);
    expect(find.byIcon(Icons.recycling_rounded), findsOneWidget);
    expect(find.text('Discover Creative Ideas'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pumpAndSettle();
    expect(find.text('Discover Creative Ideas'), findsOneWidget);
  });

  testWidgets('onboarding Next and Get Started reach login', (tester) async {
    await _pumpUpcycleApp(tester);

    expect(find.text('Discover Creative Ideas'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Create and Share Together'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Track Your Progress'), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to introduction'));
    await tester.pumpAndSettle();
    expect(find.text('Track Your Progress'), findsOneWidget);
  });

  testWidgets('all onboarding pages fill and clip to a phone viewport', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(testApp(initialLocation: AppRoute.onboarding.path));
    await tester.pumpAndSettle();

    final pageViewFinder = find.byType(PageView);
    final pageView = tester.widget<PageView>(pageViewFinder);
    final viewport = tester.getRect(pageViewFinder);
    final illustrationSizes = <Size>[];
    expect(pageView.controller?.viewportFraction, 1.0);
    expect(pageView.clipBehavior, Clip.hardEdge);

    void verifyPage(String title, String description, String imageAsset) {
      final page = find.ancestor(
        of: find.text(title),
        matching: find.byType(SingleChildScrollView),
      );
      expect(page, findsOneWidget);
      expect(tester.getSize(page).width, viewport.width);
      final frame = find.descendant(
        of: page,
        matching: find.byType(OnboardingIllustrationFrame),
      );
      expect(frame, findsOneWidget);
      illustrationSizes.add(tester.getSize(frame));
      expect(tester.getRect(frame).left, viewport.left);
      final image = find.descendant(of: frame, matching: find.byType(Image));
      expect(image, findsOneWidget);
      final imageWidget = tester.widget<Image>(image);
      expect(imageWidget.fit, BoxFit.contain);
      expect((imageWidget.image as AssetImage).assetName, imageAsset);

      for (final text in [find.text(title), find.text(description)]) {
        final textRect = tester.getRect(text);
        expect(textRect.left, greaterThanOrEqualTo(viewport.left));
        expect(textRect.right, lessThanOrEqualTo(viewport.right));
      }
      final exception = tester.takeException();
      expect(exception, isNull, reason: exception?.toString());
    }

    verifyPage(
      'Discover Creative Ideas',
      'Explore everyday materials and find inspiring upcycling projects.',
      'assets/images/onboarding/onboarding_1_discover_upcycling.png',
    );
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    verifyPage(
      'Create and Share Together',
      'Turn reusable materials into something useful and share your creations with the community.',
      'assets/images/onboarding/onboarding_2_create_share.png',
    );

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    verifyPage(
      'Track Your Progress',
      'Follow your projects from start to finish and celebrate every sustainable creation.',
      'assets/images/onboarding/onboarding_3_track_progress.png',
    );
    expect(illustrationSizes[1], illustrationSizes.first);
    expect(illustrationSizes[2], illustrationSizes.first);
  });

  testWidgets('login form displays validation messages', (tester) async {
    await _pumpUpcycleApp(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    final loginButton = find.widgetWithText(ElevatedButton, 'Login');
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pumpAndSettle();

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);

    await tester.enterText(_formEditor(0), 'not-an-email');
    await tester.enterText(_formEditor(1), 'short');
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
  });

  testWidgets('credentials stay obscured and sign in succeeds', (tester) async {
    await _pumpUpcycleApp(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.textContaining(fixturePassword), findsNothing);
    expect(find.byTooltip('Show password'), findsNothing);
    expect(tester.widget<EditableText>(_formEditor(1)).obscureText, isTrue);
    await tester.enterText(_formEditor(0), fixtureEmail);
    await tester.enterText(_formEditor(1), fixturePassword);
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Demo User!'), findsOneWidget);
  });

  testWidgets('registration validates details and opens the dashboard', (
    tester,
  ) async {
    await _pumpUpcycleApp(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('New here? Create an account'));
    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(find.text('Confirm your password.'), findsOneWidget);
    expect(
      find.text('Please accept the Terms and Conditions.'),
      findsOneWidget,
    );

    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'Demo User');
    await tester.enterText(fields.at(1), 'demo@example.com');
    await tester.enterText(fields.at(2), 'short');
    await tester.enterText(fields.at(3), 'different123');
    await tester.tap(find.text('I agree to the Terms and Conditions'));
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.enterText(fields.at(2), 'secret123');
    await tester.enterText(fields.at(3), 'secret123');
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Demo User!'), findsOneWidget);
  });

  testWidgets('gallery opens a tutorial and a recreation draft', (
    tester,
  ) async {
    await tester.pumpWidget(_dashboardApp());

    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tin Can Planter'));
    await tester.pumpAndSettle();

    expect(find.text('Project tutorial'), findsOneWidget);
    expect(find.text('Materials'), findsOneWidget);
    expect(find.text('Tools'), findsOneWidget);
    expect(find.text('Step-by-step instructions'), findsOneWidget);

    await tester.ensureVisible(find.text('Recreate project'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recreate project'));
    await tester.pumpAndSettle();

    expect(find.text('My version of Tin Can Planter'), findsOneWidget);
    await tester.tap(find.text('Save recreation'));
    await tester.pumpAndSettle();

    expect(find.text('Your recreation draft is ready.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back to gallery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My version of Tin Can Planter'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit project'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(EditableText).first,
      'Personal planter draft',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back to gallery'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Personal planter draft',
    );
    await tester.pumpAndSettle();
    expect(find.text('No projects found'), findsOneWidget);
    await tester.tap(find.text('My Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Personal planter draft'), findsOneWidget);
  });

  testWidgets('create project validates and adds it to the gallery', (
    tester,
  ) async {
    await tester.pumpWidget(
      _dashboardApp(
        pickImage: () async => ProjectImage.fromBytes(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAE0lEQVR4nGPQTfN7tS6TAYiBLAApKgXFCJ8ZRAAAAABJRU5ErkJggg==',
          ),
        ),
        arrangeProjects: (store) => store.addRecreationDraft(
          _projectFixture(
            id: 'existing-draft',
            title: 'Existing planter draft',
            category: 'Garden',
            materials: const ['Tin can'],
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Create project'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a project image'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Selected project image'), findsOneWidget);
    await tester.tap(find.text('Remove selected image'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Selected project image'), findsNothing);
    await tester.tap(find.text('Save project'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a project title.'), findsOneWidget);
    expect(find.text('Add a short project description.'), findsOneWidget);
    expect(find.text('Add at least one material.'), findsOneWidget);

    final titleField = find.byType(EditableText).at(0);
    final descriptionField = find.byType(EditableText).at(1);
    final materialsField = find.byType(EditableText).at(2);
    await tester.ensureVisible(titleField);
    await tester.enterText(titleField, 'Magazine Desk Tray');
    await tester.ensureVisible(descriptionField);
    await tester.enterText(
      descriptionField,
      'A useful tray made from reused paper and cardboard.',
    );
    await tester.ensureVisible(materialsField);
    await tester.enterText(materialsField, 'Cardboard, magazine pages, glue');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save project'));
    await tester.pumpAndSettle();

    expect(
      find.text('Project added to the community gallery.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Magazine Desk Tray'), findsOneWidget);

    await tester.tap(find.text('My Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Magazine Desk Tray'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Magazine Desk Tray'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('project details can open and save the edit form', (
    tester,
  ) async {
    await tester.pumpWidget(_dashboardApp());
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tin Can Planter'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit project'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(EditableText).first,
      'Tin Can Planter Updated',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Tin Can Planter Updated'), findsOneWidget);
    expect(find.text('Project details updated.'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to gallery'));
    await tester.pumpAndSettle();
    expect(find.text('Tin Can Planter Updated'), findsOneWidget);

    await tester.tap(find.text('My Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Tin Can Planter Updated'), findsOneWidget);
  });

  testWidgets('My Projects filters statuses and opens project details', (
    tester,
  ) async {
    await tester.pumpWidget(_dashboardApp());
    await tester.tap(find.text('My Projects'));
    await tester.pumpAndSettle();

    expect(find.text('All your projects'), findsOneWidget);
    expect(find.byTooltip('Update project status'), findsWidgets);

    await tester.tap(find.byTooltip('Update project status').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuItem<String>).at(1));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'In Progress'));
    await tester.pumpAndSettle();
    expect(find.text('In Progress'), findsWidgets);
    expect(find.text('2 projects'), findsOneWidget);

    await tester.tap(find.byType(ProjectCard).first);
    await tester.pumpAndSettle();
    expect(find.text('Project tutorial'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to gallery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Your activity'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('gallery search and category filters update the results', (
    tester,
  ) async {
    await tester.pumpWidget(
      _dashboardApp(
        arrangeProjects: (store) {
          store.updateExistingProject(
            _projectFixture(
              id: 'tin-can-planter',
              title: 'Tin Can Planter Updated',
              category: 'Garden',
              materials: const ['Tin can', 'Potting mix'],
            ),
          );
          store.addCommunityProject(
            _projectFixture(
              id: 'magazine-desk-tray',
              title: 'Magazine Desk Tray',
              category: 'Other',
              materials: const ['Magazines'],
            ),
          );
        },
      ),
    );
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Potting mix');
    await tester.pumpAndSettle();
    expect(find.text('2 projects'), findsOneWidget);
    expect(find.text('Tin Can Planter Updated'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Decor'));
    await tester.pumpAndSettle();
    expect(find.text('No projects found'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Glass Jar Lantern'), findsOneWidget);
    expect(find.text('1 projects'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Other'));
    await tester.pumpAndSettle();
    expect(find.text('Magazine Desk Tray'), findsOneWidget);
  });

  testWidgets('profile account details, preferences and logout cancel work', (
    tester,
  ) async {
    await tester.pumpWidget(_dashboardApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Your activity'), findsOneWidget);

    final accountDetailsTile = find.byKey(
      const ValueKey('profile-account-details'),
    );
    await tester.scrollUntilVisible(accountDetailsTile, 120);
    await tester.tap(accountDetailsTile);
    await tester.pumpAndSettle();
    expect(find.text('Account role'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to profile'));
    await tester.pumpAndSettle();

    final emailSwitch = find.byType(SwitchListTile).first;
    await tester.ensureVisible(emailSwitch);
    await tester.tap(emailSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(emailSwitch).value, isFalse);

    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Log out'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Demo User'), findsWidgets);
  });

  testWidgets('core screens build without overflow at phone and tablet sizes', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [const Size(320, 568), const Size(1280, 800)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;

      await _pumpUpcycleApp(tester);
      expect(tester.takeException(), isNull, reason: 'onboarding at $size');
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'login at $size');

      await tester.ensureVisible(find.text('New here? Create an account'));
      await tester.tap(find.text('New here? Create an account'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'register at $size');

      await tester.pumpWidget(_dashboardApp());
      expect(tester.takeException(), isNull, reason: 'dashboard at $size');
      await tester.tap(find.byTooltip('Create project'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'create form at $size');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      for (final destination in ['Explore', 'My Projects', 'Profile', 'Home']) {
        await tester.tap(find.text(destination));
        await tester.pumpAndSettle();
        expect(
          find.text(switch (destination) {
            'Explore' => 'Ideas to make and share',
            'My Projects' => 'Keep your upcycling ideas moving.',
            'Profile' => 'Your activity',
            _ => 'Hello, Demo User!',
          }),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull, reason: '$destination at $size');
      }

      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ProjectCard).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'details at $size');
      await tester.tap(find.byTooltip('Edit project'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'edit form at $size');
    }
  });

  testWidgets('Profile shows account information and logs out to onboarding', (
    tester,
  ) async {
    await _pumpUpcycleApp(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    await tester.enterText(_formEditor(0), fixtureEmail);
    await tester.enterText(_formEditor(1), fixturePassword);
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Demo User'), findsOneWidget);
    expect(find.text('Your activity'), findsOneWidget);
    expect(find.text('My contributions'), findsOneWidget);
    expect(find.text('Account settings'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(find.text('Discover Creative Ideas'), findsOneWidget);
  });

  testWidgets('account details edit profile and delete back to login', (
    tester,
  ) async {
    await tester.pumpWidget(_dashboardApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final accountDetailsTile = find.byKey(
      const ValueKey('profile-account-details'),
    );
    await tester.scrollUntilVisible(accountDetailsTile, 120);
    await tester.tap(accountDetailsTile);
    await tester.pumpAndSettle();

    expect(find.text('Account details'), findsOneWidget);
    expect(find.text('Demo User'), findsWidgets);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Community member'), findsOneWidget);
    expect(find.text('Email verified'), findsNothing);

    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).at(0), 'Mira Tan');
    await tester.enterText(find.byType(EditableText).at(1), 'mira@example.com');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile details saved.'), findsOneWidget);
    expect(find.text('Mira Tan'), findsWidgets);
    expect(find.text('mira@example.com'), findsOneWidget);

    await tester.ensureVisible(find.text('Delete account'));
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('Delete account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Account details'), findsOneWidget);

    await tester.ensureVisible(find.text('Delete account'));
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(
      find.text('Your account was deleted. Register to create a new one.'),
      findsOneWidget,
    );
  });
}
