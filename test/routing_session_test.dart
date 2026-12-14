import 'package:dart_application/app/app.dart';
import 'package:dart_application/app/destinations.dart';
import 'package:dart_application/app/router.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/projects/application/project_providers.dart';
import 'package:dart_application/widgets/floating_pill_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/test_app.dart';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(UpcycleApp)));

GoRouter _router(WidgetTester tester) =>
    _container(tester).read(appRouterProvider);

Uri _location(WidgetTester tester) =>
    _router(tester).routerDelegate.currentConfiguration.uri;

class _SessionFixture extends SessionController {
  _SessionFixture(this.initial);

  final AppSession initial;

  @override
  AsyncValue<AppSession?> build() => AsyncData(initial);

  void replaceSession(AppSession? session) => state = AsyncData(session);
}

Future<void> _signInWithDemo(
  WidgetTester tester, {
  String email = fixtureEmail,
  String password = fixturePassword,
}) async {
  final fields = find.byType(EditableText);
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), password);
  final login = find.widgetWithText(ElevatedButton, 'Login');
  await tester.ensureVisible(login);
  await tester.tap(login);
  await tester.pumpAndSettle();
}

Future<void> _logout(WidgetTester tester) async {
  final logout = find.widgetWithText(OutlinedButton, 'Log out');
  await tester.ensureVisible(logout);
  await tester.tap(logout);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('launching a protected project link signs in and resumes it', (
    tester,
  ) async {
    const path = '/community/project/tin-can-planter';
    await tester.pumpWidget(testApp(initialLocation: path));
    await tester.pumpAndSettle();

    expect(_location(tester).path, AppRoute.login.path);
    expect(_location(tester).queryParameters['from'], path);
    expect(find.text('Project tutorial'), findsNothing);

    await _signInWithDemo(tester);
    expect(_location(tester).path, path);
    expect(find.text('Tin Can Planter'), findsOneWidget);
    expect(find.byType(FloatingPillNavigationBar), findsNothing);

    await tester.tap(find.byTooltip('Back to gallery'));
    await tester.pumpAndSettle();
    expect(_location(tester).path, AppRoute.explore.path);
    expect(find.byType(FloatingPillNavigationBar), findsOneWidget);
  });

  testWidgets('initial platform route is honored by the production bootstrap', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.defaultRouteNameTestValue = AppRoute.projects.path;
    addTearDown(dispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    expect(_location(tester).path, AppRoute.login.path);
    expect(_location(tester).queryParameters['from'], AppRoute.projects.path);
    await _signInWithDemo(tester);
    expect(_location(tester).path, AppRoute.projects.path);
    expect(find.text('All your projects'), findsOneWidget);
  });

  testWidgets('external return addresses are ignored after login', (
    tester,
  ) async {
    final location = Uri(
      path: AppRoute.login.path,
      queryParameters: {'from': 'https://example.com/community/home'},
    );
    await tester.pumpWidget(testApp(initialLocation: location.toString()));
    await tester.pumpAndSettle();

    await _signInWithDemo(tester);
    expect(_location(tester).path, AppRoute.home.path);
    expect(_location(tester).hasAuthority, isFalse);
  });

  testWidgets('invalid prototype credentials leave the session signed out', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(initialLocation: AppRoute.login.path));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(TextFormField),
      matching: find.byType(EditableText),
    );
    await tester.enterText(fields.at(0), fixtureEmail);
    await tester.enterText(fields.at(1), 'wrong-password');
    final login = find.widgetWithText(ElevatedButton, 'Login');
    await tester.ensureVisible(login);
    await tester.tap(login);
    await tester.pumpAndSettle();

    expect(find.text('The email or password is incorrect.'), findsOneWidget);
    expect(_container(tester).read(activeSessionProvider), isNull);
    expect(_location(tester).path, AppRoute.login.path);
  });

  testWidgets('unknown routes and missing projects offer recovery', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(initialLocation: '/missing-destination', signedIn: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Page not found'), findsOneWidget);
    await tester.tap(find.text('Community home'));
    await tester.pumpAndSettle();
    expect(_location(tester).path, AppRoute.home.path);

    _router(tester).go('/community/project/missing-project');
    await tester.pumpAndSettle();
    expect(find.text('Project not found'), findsOneWidget);
    await tester.tap(find.text('Community home'));
    await tester.pumpAndSettle();
    expect(_location(tester).path, AppRoute.home.path);
  });

  testWidgets(
    'direct account and editor routes have predictable back and save behavior',
    (tester) async {
      await tester.pumpWidget(
        testApp(initialLocation: AppRoute.accountDetails.path, signedIn: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Account details'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to profile'));
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.profile.path);

      _router(tester).go('/community/project/tin-can-planter/edit');
      await tester.pumpAndSettle();
      expect(find.text('Edit project'), findsOneWidget);
      await tester.enterText(
        find.byType(EditableText).first,
        'Direct link planter',
      );
      final save = find.text('Save changes');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(_location(tester).path, '/community/project/tin-can-planter');
      expect(find.text('Direct link planter'), findsOneWidget);
    },
  );

  testWidgets(
    'tab switching preserves search and platform back returns to its origin',
    (tester) async {
      await tester.pumpWidget(
        testApp(initialLocation: AppRoute.explore.path, signedIn: true),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'potting mix');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(find.text('2 projects'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.explore.path);
      expect(find.text('2 projects'), findsOneWidget);
      await tester.tap(find.text('Tin Can Planter'));
      await tester.pumpAndSettle();
      expect(find.text('Project tutorial'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Project tutorial'), findsNothing);
      expect(find.text('2 projects'), findsOneWidget);
    },
  );

  testWidgets('Community-only sessions cannot select Education capabilities', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(initialLocation: AppRoute.learning.path, signedIn: true),
    );
    await tester.pumpAndSettle();
    expect(_location(tester).path, AppRoute.home.path);
    _router(tester).goNamed(AppRoute.teaching.name);
    await tester.pumpAndSettle();
    expect(_location(tester).path, AppRoute.home.path);
    _router(tester).goNamed(AppRoute.education.name);
    await tester.pumpAndSettle();
    expect(_location(tester).path, AppRoute.home.path);
    expect(
      _container(tester).read(activeSessionProvider)!.educationAccess,
      isEmpty,
    );
  });

  testWidgets(
    'granted contexts are independent and revocation revalidates the current route',
    (tester) async {
      final session = _SessionFixture(
        AppSession(
          accountId: 'dual-role-fixture',
          educationAccess: {
            EducationContext.learning,
            EducationContext.teaching,
          },
        ),
      );
      await tester.pumpWidget(
        testApp(
          initialLocation: AppRoute.education.path,
          sessionController: session,
        ),
      );
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.learning.path);
      expect(find.text('Learning'), findsOneWidget);
      _router(tester).goNamed(AppRoute.teaching.name);
      await tester.pumpAndSettle();
      expect(find.text('Teaching'), findsOneWidget);

      session.replaceSession(
        AppSession(
          accountId: 'dual-role-fixture',
          educationAccess: {EducationContext.learning},
        ),
      );
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.home.path);
      _router(tester).goNamed(AppRoute.learning.name);
      await tester.pumpAndSettle();
      expect(find.text('Learning'), findsOneWidget);
      expect(
        _container(tester).read(activeSessionProvider)!.accountId,
        'dual-role-fixture',
      );
    },
  );

  testWidgets('teaching-only fixtures enter teaching and are denied learning', (
    tester,
  ) async {
    final session = _SessionFixture(
      AppSession(
        accountId: 'teaching-fixture',
        educationAccess: {EducationContext.teaching},
      ),
    );
    await tester.pumpWidget(
      testApp(
        initialLocation: AppRoute.education.path,
        sessionController: session,
      ),
    );
    await tester.pumpAndSettle();
    expect(_location(tester).path, AppRoute.teaching.path);
    _router(tester).goNamed(AppRoute.learning.name);
    await tester.pumpAndSettle();
    expect(_location(tester).path, AppRoute.home.path);
  });

  testWidgets(
    'dual-role workspace choices switch contexts in the same session',
    (tester) async {
      final session = _SessionFixture(
        AppSession(
          accountId: 'workspace-fixture',
          educationAccess: {
            EducationContext.learning,
            EducationContext.teaching,
          },
        ),
      );
      await tester.pumpWidget(
        testApp(
          initialLocation: AppRoute.workspaces.path,
          sessionController: session,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teaching'));
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.teaching.path);

      await tester.tap(find.text('Switch workspace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Learning'));
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.learning.path);
      expect(
        _container(tester).read(activeSessionProvider)?.accountId,
        'workspace-fixture',
      );

      session.replaceSession(AppSession(accountId: 'workspace-fixture'));
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.home.path);
    },
  );

  testWidgets(
    'logout discards the project store and re-entry still requires login',
    (tester) async {
      await tester.pumpWidget(
        testApp(initialLocation: AppRoute.profile.path, signedIn: true),
      );
      await tester.pumpAndSettle();
      final container = _container(tester);
      final signedInStore = container.read(projectStoreProvider);
      final project = signedInStore.findById('tin-can-planter')!;
      signedInStore.updateProjectStatus(project, 'In Progress');
      await tester.pumpAndSettle();

      await _logout(tester);
      expect(_location(tester).path, AppRoute.onboarding.path);
      expect(container.read(activeSessionProvider), isNull);
      expect(_router(tester).canPop(), isFalse);
      expect(find.byType(FloatingPillNavigationBar), findsNothing);

      _router(tester).goNamed(AppRoute.profile.name);
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.login.path);
      await _signInWithDemo(tester);
      expect(_location(tester).path, AppRoute.profile.path);
      final newStore = container.read(projectStoreProvider);
      expect(identical(newStore, signedInStore), isFalse);
      expect(newStore.findById(project.id)!.status, project.status);
    },
  );

  testWidgets(
    'an account change clears tab state and excludes the prior account store',
    (tester) async {
      final session = _SessionFixture(AppSession(accountId: 'first-account'));
      await tester.pumpWidget(
        testApp(
          initialLocation: AppRoute.explore.path,
          sessionController: session,
        ),
      );
      await tester.pumpAndSettle();
      final container = _container(tester);
      final previousStore = container.read(projectStoreProvider);
      await tester.enterText(
        find.byType(TextField).first,
        'previous account search',
      );
      await tester.pumpAndSettle();
      expect(find.text('No projects found'), findsOneWidget);

      session.replaceSession(AppSession(accountId: 'second-account'));
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.home.path);
      expect(
        identical(previousStore, container.read(projectStoreProvider)),
        isFalse,
      );

      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(find.text('previous account search'), findsNothing);
      expect(find.text('5 projects'), findsOneWidget);
    },
  );

  testWidgets(
    'logout works after deletion, re-registration and another login',
    (tester) async {
      await tester.pumpWidget(
        testApp(initialLocation: AppRoute.accountDetails.path, signedIn: true),
      );
      await tester.pumpAndSettle();

      final delete = find.text('Delete account');
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete account'));
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.login.path);
      expect(
        find.text('Your account was deleted. Register to create a new one.'),
        findsOneWidget,
      );

      final register = find.text('New here? Create an account');
      await tester.ensureVisible(register);
      await tester.tap(register);
      await tester.pumpAndSettle();
      final fields = find.byType(EditableText);
      await tester.enterText(fields.at(0), 'Routing Fixture');
      await tester.enterText(fields.at(1), 'routing@example.com');
      await tester.enterText(fields.at(2), 'fixturePass123');
      await tester.enterText(fields.at(3), 'fixturePass123');
      final terms = find.byType(Checkbox);
      await tester.ensureVisible(terms);
      await tester.tap(terms);
      final create = find.widgetWithText(ElevatedButton, 'Create account');
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(_location(tester).path, AppRoute.home.path);

      _router(tester).goNamed(AppRoute.profile.name);
      await tester.pumpAndSettle();
      await _logout(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      await _signInWithDemo(
        tester,
        email: 'routing@example.com',
        password: 'fixturePass123',
      );
      _router(tester).goNamed(AppRoute.profile.name);
      await tester.pumpAndSettle();
      expect(find.text('Routing Fixture'), findsOneWidget);
      await _logout(tester);
      expect(_location(tester).path, AppRoute.onboarding.path);
      expect(_router(tester).canPop(), isFalse);
      expect(_container(tester).read(activeSessionProvider), isNull);
    },
  );
}
