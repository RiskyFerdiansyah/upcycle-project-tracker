import 'package:dart_application/app/app.dart';
import 'package:dart_application/app/app_configuration.dart';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/core/firebase/firebase_environment.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/community/domain/publication.dart';
import 'package:dart_application/features/demo/demo_projects.dart';
import 'package:dart_application/features/demo/demo_publications.dart';
import 'package:dart_application/features/demo/demo_scope.dart';
import 'package:dart_application/features/education/application/education_providers.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/features/projects/domain/project_repository.dart';
import 'package:dart_application/features/projects/domain/project_structure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final denied = throwsA(
    isA<DatabaseFailure>().having(
      (f) => f.issue,
      'issue',
      DatabaseIssue.permissionDenied,
    ),
  );
  const empty = ProjectDraft(title: 'Small tray', description: '');
  final structure = ProjectStructure(
    materials: [
      const ProjectMaterial(name: 'Cardboard', quantity: 2, unit: 'sheets'),
    ],
    tools: [const ProjectTool('Ruler')],
    steps: [
      const ProjectStep(
        id: 'one',
        title: 'Fold',
        instruction: 'Fold the corners.',
        isRequired: true,
      ),
    ],
  );

  test('demo never resolves a Firebase configuration, unknown modes fail', () {
    FirebaseEmulatorConfiguration? resolve(String mode) => FirebaseEnvironment(
      selection: mode,
    ).resolve(isWeb: true, platform: TargetPlatform.android);
    expect(resolve('demo'), isNull);
    expect(resolve('prototype'), isNull);
    expect(resolve('emulator')?.host, '127.0.0.1');
    expect(() => resolve('production'), throwsA(isA<FirebaseSetupFailure>()));
    expect(() => resolve('demo '), throwsA(isA<FirebaseSetupFailure>()));
  });

  test('public tutorials, bundled photos and filters are read only', () async {
    final repo = DemoPublications();
    final cards = (await repo.page()).records;
    expect(cards.length, 3);
    expect(cards.first.id, 'garden');
    for (final card in cards) {
      final detail = (await repo.detail(card.id))!;
      expect(detail.steps.length, card.stepCount);
      expect(detail.materials, isNotEmpty);
      expect(detail.tools, isNotEmpty);
      final cover = await repo.photo(card.photo(PhotoSlot.cover));
      final result = await repo.photo(card.photo(PhotoSlot.result));
      expect(cover.take(2), [255, 216]);
      expect(result.take(2), [255, 216]);
      expect(cover, isNot(equals(result)));
    }
    Future<List<String>> ids(
      String text, {
      String? category,
      String? difficulty,
    }) async => (await repo.page(
      query: (
        prefix: text,
        category: category,
        difficulty: difficulty,
        alphabetical: true,
      ),
    )).records.map((p) => p.id).toList();
    expect(await ids(''), ['organiser', 'tote', 'garden']);
    expect(await ids('tIN c', category: 'Garden', difficulty: 'Easy'), [
      'garden',
    ]);
    expect(await ids('can'), isEmpty);
    expect(await ids('tin', difficulty: 'Medium'), isEmpty);
    expect(await ids('', category: 'Fashion'), ['tote']);
    expect(await repo.detail('../private'), isNull);
    const source = (projectId: 'garden', revision: 1);
    const selection = (category: 'Garden', difficulty: 'Easy');
    await expectLater(repo.preview(source, selection), denied);
    await expectLater(
      repo.publish(source, (
        tutorial: (await repo.detail('garden'))!,
        cover: await repo.photo(cards.first.photo(PhotoSlot.cover)),
        result: await repo.photo(cards.first.photo(PhotoSlot.result)),
        digest: '',
        revision: 1,
        selection: selection,
      ), 'test'),
      denied,
    );
    await expectLater(repo.archive(source, 1, 'test'), denied);
  });

  test(
    'local lifecycle guards, checklist and versioned structure survive reload',
    () async {
      String? storage;
      DemoProjects open() =>
          DemoProjects(() => storage, (value) => storage = value);
      var repo = open();
      final id = await repo.createProject(empty);
      Future<ProjectRecord> latest() async =>
          (await repo.readProject(id)).value!;
      final draft = await latest();
      expect(draft.isStandaloneDraft, isTrue);
      await expectLater(
        repo.completeProject(draft),
        throwsA(isA<DatabaseFailure>()),
      );
      await repo.updateProject(
        id,
        ProjectDraft(title: 'Tray', description: '', structure: structure),
        expectedRevision: 1,
      );
      await expectLater(
        repo.updateProject(id, empty, expectedRevision: 1),
        throwsA(isA<DatabaseFailure>()),
      );
      await expectLater(
        repo.completeProject(await latest()),
        throwsA(isA<DatabaseFailure>()),
      );
      await repo.setStepChecked(await latest(), 'one', true);
      await expectLater(repo.deleteProject(id, expectedRevision: 3), denied);
      await repo.completeProject(await latest());
      repo = open();
      final saved = await latest();
      expect(saved.title, 'Tray');
      expect(saved.structure!.materials.single.quantity, 2);
      expect(saved.structure!.tools.single.name, 'Ruler');
      expect(saved.structure!.steps.single.isChecked, isTrue);
      expect(saved.progress, ProjectProgress.completed);
      await expectLater(
        repo.updateProject(id, empty, expectedRevision: saved.revision),
        denied,
      );
      await repo.reopenProject(saved);
      expect((await latest()).progress, ProjectProgress.inProgress);
      await repo.setStepChecked(await latest(), 'one', false);
      await repo.deleteProject(id, expectedRevision: (await latest()).revision);
      expect((await open().readMyProjects()).records, isEmpty);
      await repo.createProject(empty);
      repo.reset();
      expect(storage, isNull);
    },
  );

  test('blocked, full or malformed storage keeps new work in memory', () async {
    for (final repo in [
      DemoProjects(() => throw StateError('blocked'), (_) {}),
      DemoProjects(() => 'bad data', (_) {}),
      DemoProjects(() => null, (value) {
        if (value != null) throw StateError('quota');
      }),
    ]) {
      await repo.createProject(empty);
      expect(repo.persistent.value, isFalse);
      expect((await repo.readMyProjects()).records.single.title, 'Small tray');
    }
  });

  if (publicDemo) {
    test(
      'public build denies login and Education even outside DemoScope',
      () async {
        final container = ProviderContainer.test();
        expect(container.read(isolatedEducationProvider), isFalse);
        await expectLater(
          container.read(educationRepositoryProvider.future),
          denied,
        );
        Object? loginError;
        container.listen(
          sessionRepositoryProvider,
          (_, _) => fail('Unexpected demo login'),
          fireImmediately: true,
          onError: (e, _) => loginError = e,
        );
        expect(
          loginError,
          isA<AuthFailure>().having(
            (e) => e.issue,
            'issue',
            AuthIssue.unavailable,
          ),
        );
      },
    );
    testWidgets(
      'onboarding enters as Sam with no account or workspace actions',
      (tester) async {
        await tester.pumpWidget(const DemoScope(child: UpcycleApp()));
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(betaLabel, findRichText: true),
          findsOneWidget,
        );
        await tester.tap(find.text('Explore Demo'));
        await tester.pumpAndSettle();
        expect(find.text('Hello, Sam!'), findsOneWidget);
        expect(find.byTooltip('Switch workspace'), findsNothing);
        expect(find.text('Login'), findsNothing);
        expect(find.text('Create project'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
