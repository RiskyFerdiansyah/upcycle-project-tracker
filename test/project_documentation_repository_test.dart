import 'dart:convert';
import 'dart:typed_data';

import 'package:dart_application/app/destinations.dart';
import 'package:dart_application/core/database/database_helper.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/projects/application/private_project_providers.dart';
import 'package:dart_application/features/projects/data/firestore_project_repository.dart';
import 'package:dart_application/screens/project/private_project_screen.dart';
import 'package:dart_application/screens/my_projects/private_projects_content.dart';
import 'package:go_router/go_router.dart';
import 'package:dart_application/core/database/database_providers.dart';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/projects/data/firestore_project_documentation_repository.dart';
import 'package:dart_application/features/projects/domain/project_media_store.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/features/projects/application/project_documentation_providers.dart';
import 'package:dart_application/screens/project/project_documentation_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _uid = 'synthetic-owner';
const _confirmed = DatabaseMetadata(
  isFromCache: false,
  hasPendingWrites: false,
);
const _slot = 'SyntheticNoteIdentifier1';
final _projectKey = DocumentKey(
  DatabaseCollection.projects,
  'synthetic-owner~project',
);
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAE0lEQVR4nGPQTfN7tS6TAYiBLAApKgXFCJ8ZRAAAAABJRU5ErkJggg==',
);

class _Database extends Fake implements DatabaseHelper {
  final records = <DocumentKey, Map<String, Object?>>{};
  DatabaseCollection? rejectNextCreate;

  @override
  Future<void> create(DocumentKey key, Map<String, Object?> fields) async {
    if (rejectNextCreate == key.collection) {
      rejectNextCreate = null;
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    if (records.containsKey(key)) {
      throw const DatabaseFailure(DatabaseIssue.alreadyExists);
    }
    records[key] = {
      ...fields,
      'schemaVersion': 1,
      'revision': 1,
      'createdAt': DateTime.utc(2025),
      'updatedAt': DateTime.utc(2025),
    };
  }

  @override
  Future<DatabaseRead<DatabaseDocument>> read(
    DocumentKey key, {
    DatabaseReadSource source = DatabaseReadSource.server,
  }) async => DatabaseRead(
    value: records[key] == null
        ? null
        : DatabaseDocument(key, records[key]!, _confirmed),
    metadata: _confirmed,
  );

  @override
  Future<DatabasePage<DatabaseDocument>> query(
    DatabaseQuery query, {
    DatabaseReadSource source = DatabaseReadSource.server,
    DatabaseCursor? after,
  }) async => DatabasePage(
    records: [
      for (final record in records.entries)
        if (record.key.collection == query.collection &&
            record.key.projectId == query.project?.id &&
            query.filters.every(
              (filter) =>
                  filter.comparison != DatabaseComparison.equal ||
                  record.value[filter.field.name] == filter.value,
            ))
          DatabaseDocument(record.key, record.value, _confirmed),
    ],
    metadata: _confirmed,
  );

  @override
  Future<void> update(
    DocumentKey key,
    Map<String, Object?> fields, {
    int? expectedRevision,
  }) async {
    final before = records[key]!;
    if (before['revision'] != expectedRevision) {
      throw const DatabaseFailure(DatabaseIssue.conflict);
    }
    records[key] = {...before, ...fields, 'revision': expectedRevision! + 1};
  }

  @override
  Future<void> delete(DocumentKey key, {int? expectedRevision}) async {
    if (records[key]!['revision'] != expectedRevision) {
      throw const DatabaseFailure(DatabaseIssue.conflict);
    }
    records.remove(key);
  }
}

class _Media extends Fake implements ProjectMediaStore {
  final staged = <String>{};
  bool failUpload = false;
  bool failRemoval = false;
  void Function(String)? onDiscard;

  @override
  Future<Uint8List> readImage({
    required String projectId,
    required String mediaId,
  }) async {
    if (!staged.contains(mediaId)) {
      throw const ProjectMediaFailure(ProjectMediaIssue.unavailable);
    }
    return _png;
  }

  @override
  Future<String> stageImage({
    required String projectId,
    required String mediaId,
    required ProjectImage image,
    required void Function(double) onProgress,
  }) async {
    staged.add(mediaId);
    onProgress(.5);
    if (failUpload) {
      throw const ProjectMediaFailure(ProjectMediaIssue.interrupted);
    }
    onProgress(1);
    return 'private/$_uid/projects/$projectId/$mediaId';
  }

  @override
  Future<void> discardStagedImage(String objectPath) async {
    final id = objectPath.split('/').last;
    onDiscard?.call(id);
    if (failRemoval) {
      throw const ProjectMediaFailure(ProjectMediaIssue.unavailable);
    }
    staged.remove(id);
  }
}

void main() {
  late _Media media;
  late _Database database;
  late FirestoreProjectDocumentationRepository repository;
  late String signedIn;

  Future<ProjectRecord> readProject() async =>
      ProjectRecord.fromDocument((await database.read(_projectKey)).value!);

  setUp(() async {
    signedIn = _uid;
    database = _Database();
    media = _Media();
    repository = FirestoreProjectDocumentationRepository(
      database,
      DatabaseAccountScope.forCurrentUid(_uid, () => signedIn),
      media,
    );
    await database.create(_projectKey, {
      'ownerUid': _uid,
      'title': 'Synthetic tray',
      'description': '',
      'origin': 'original',
      'progressStatus': 'not_started',
      'completedSteps': 0,
      'totalSteps': 0,
    });
  });

  Future<void> editor(
    WidgetTester tester,
    PickProjectImage pick, {
    ProjectRecord? existing,
  }) async {
    final router = GoRouter(
      initialLocation: '/editor',
      routes: [
        GoRoute(
          path: '/editor',
          builder: (_, _) =>
              PrivateProjectForm(accountId: _uid, project: existing),
        ),
        GoRoute(
          path: AppRoute.projects.path,
          name: AppRoute.projects.name,
          builder: (_, _) =>
              const Scaffold(body: PrivateProjectsContent(accountId: _uid)),
        ),
        GoRoute(
          path: AppRoute.privateProjectDetails.path,
          name: AppRoute.privateProjectDetails.name,
          builder: (_, _) => const Scaffold(body: Text('Saved details')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          activeSessionProvider.overrideWithValue(AppSession(accountId: _uid)),
          privateProjectRepositoryProvider(_uid).overrideWith(
            (_) async => FirestoreProjectRepository(
              database,
              DatabaseAccountScope.forCurrentUid(_uid, () => signedIn),
            ),
          ),
          projectDocumentationRepositoryProvider(
            _uid,
          ).overrideWith((_) async => repository),
          pickProjectImageProvider.overrideWithValue(pick),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester t, String label) async {
    final target = find.text(label);
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets(
    'gallery cancel and error preserve text and pending preview, removal stays local',
    (t) async {
      await t.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => t.binding.setSurfaceSize(null));
      var call = 0;
      await editor(
        t,
        () async => switch (call++) {
          0 => ProjectImage.fromBytes(_png),
          1 => null,
          _ => throw Exception('private device path'),
        },
      );
      await t.enterText(find.byType(TextFormField).first, 'My planter');
      await press(t, 'Choose image');
      await press(t, 'Replace image');
      expect(find.textContaining('Selection cancelled'), findsOneWidget);
      expect(find.bySemanticsLabel('Selected image preview'), findsOneWidget);
      await press(t, 'Replace image');
      expect(find.textContaining('Could not open'), findsOneWidget);
      expect(find.textContaining('private device path'), findsNothing);
      expect(find.text('My planter'), findsOneWidget);
      await press(t, 'Remove selected image');
      expect(find.text('Choose image'), findsOneWidget);
      expect(media.staged, isEmpty);
    },
  );

  testWidgets(
    'upload retry does not duplicate the new draft and list restores its cover',
    (t) async {
      media.failUpload = true;
      await editor(t, () async => ProjectImage.fromBytes(_png));
      await t.enterText(find.byType(TextFormField).first, 'Tin planter');
      await press(t, 'Choose image');
      await press(t, 'Save private draft');
      expect(find.textContaining('Draft saved.'), findsOneWidget);
      expect(find.bySemanticsLabel('Selected image preview'), findsOneWidget);
      media.failUpload = false;
      await press(t, 'Retry image');
      final created = database.records.entries.singleWhere(
        (entry) => entry.value['title'] == 'Tin planter',
      );
      expect(created.value['revision'], 2);
      expect(media.staged, hasLength(1));
      expect(find.bySemanticsLabel('Private project cover'), findsOneWidget);
      await t.tap(find.byTooltip('Refresh projects'));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Private project cover'), findsOneWidget);
    },
  );

  testWidgets(
    'edit adds, replaces and removes a persisted cover without removing history safeguards',
    (t) async {
      Future<ProjectImage?> choose() async => ProjectImage.fromBytes(_png);
      await editor(t, choose, existing: await readProject());
      await press(t, 'Choose image');
      await press(t, 'Save changes');
      expect(find.text('Saved details'), findsOneWidget);
      final id = media.staged.single;
      await editor(t, choose, existing: await readProject());
      expect(find.bySemanticsLabel('Project cover'), findsOneWidget);
      await press(t, 'Replace image');
      await press(t, 'Save changes');
      expect(media.staged.single, isNot(id));
      await editor(t, choose, existing: await readProject());
      await press(t, 'Remove saved image');
      await press(t, 'Undo removal');
      expect(find.bySemanticsLabel('Project cover'), findsOneWidget);
      await press(t, 'Remove saved image');
      await press(t, 'Save changes');
      expect(media.staged, isEmpty);
      expect((await repository.readCover(_projectKey)).value, isNull);
      expect((await readProject()).isStandaloneDraft, isFalse);
    },
  );

  test(
    'private image decodes are bounded, aspect preserving and evicted',
    () async {
      final container = ProviderContainer.test();
      for (final thumbnail in [true, false]) {
        final provider = privateImageProvider((
          bytes: _png,
          thumbnail: thumbnail,
        ));
        final subscription = container.listen(provider, (_, _) {});
        final decode = subscription.read();
        expect(decode.width, thumbnail ? 160 : 1280);
        expect(decode.height, thumbnail ? 160 : 680);
        expect(decode.policy, ResizeImagePolicy.fit);
        expect(decode.allowUpscaling, isFalse);
        expect((decode.imageProvider as MemoryImage).bytes, same(_png));
        subscription.close();
        await container.pump();
        expect(container.exists(provider), isFalse);
      }
    },
  );

  test('a changed UID cannot attach an editor cover', () async {
    signedIn = 'other';
    await expectLater(
      repository.saveEditorCover(
        key: _projectKey,
        image: ProjectImage.fromBytes(_png),
        previous: null,
        onProgress: (_) {},
      ),
      throwsA(isA<DatabaseFailure>()),
    );
    expect(media.staged, isEmpty);
  });

  test(
    'images copy the selected bytes and reject bad formats and excess sizes',
    () {
      final bytes = Uint8List.fromList(_png);
      final image = ProjectImage.fromBytes(bytes);
      bytes[0] = 0;
      expect(image.bytes[0], 137);
      expect(image.contentType, 'image/png');
      expect(
        () => ProjectImage.fromBytes(Uint8List(3)),
        throwsA(isA<ProjectMediaFailure>()),
      );
      expect(
        () => ProjectImage.fromBytes(Uint8List(ProjectImage.maxBytes + 1)),
        throwsA(isA<ProjectMediaFailure>()),
      );
    },
  );

  test(
    'notes are revisioned and opting in permanently protects standalone deletion',
    () async {
      const slot = _slot;
      final project = await readProject();
      await repository.save(
        project: project,
        slot: slot,
        note: '  First note  ',
        previous: null,
        image: null,
        clearImage: false,
        onProgress: (_) {},
      );
      final marked = await readProject();
      expect(marked.documentationEnabled, isTrue);
      expect(marked.isStandaloneDraft, isFalse);
      final note = (await repository.readHistory(_projectKey)).records.single;
      expect(note.note, 'First note');
      await repository.save(
        project: marked,
        slot: slot,
        note: 'Edited note',
        previous: note,
        image: null,
        clearImage: false,
        onProgress: (_) {},
      );
      await expectLater(
        repository.remove(marked, note),
        throwsA(isA<DatabaseFailure>()),
      );
      final edited = (await repository.readHistory(_projectKey)).records.single;
      expect(edited.revision, 2);
      expect(await repository.remove(marked, edited), isTrue);
      expect((await repository.readHistory(_projectKey)).records, isEmpty);
      expect((await readProject()).documentationEnabled, isTrue);
      signedIn = 'different-synthetic-owner';
      await expectLater(
        repository.readHistory(_projectKey),
        throwsA(isA<DatabaseFailure>()),
      );
    },
  );

  testWidgets('documentation action opens the editor and persists a note', (
    tester,
  ) async {
    late ProjectRecord project;
    await tester.runAsync(() async {
      project = await readProject();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectDocumentationRepositoryProvider(
            _uid,
          ).overrideWith((_) async => repository),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ProjectDocumentationSection(
              project: project,
              accountId: _uid,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add progress note'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField),
      'Synthetic documentation',
    );
    await tester.tap(find.text('Save documentation'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      database.records.values.singleWhere(
        (fields) => fields.containsKey('note'),
      )['note'],
      'Synthetic documentation',
    );
  });

  test(
    'replacement commits the new reference before retiring and deleting the old image',
    () async {
      final project = await readProject();
      final progress = <double>[];
      final image = ProjectImage.fromBytes(_png);
      await repository.save(
        project: project,
        slot: 'cover',
        note: '',
        previous: null,
        image: image,
        clearImage: false,
        onProgress: progress.add,
      );
      expect(progress, [.5, 1]);
      final first = (await repository.readCover(_projectKey)).value!;
      final ticket = DocumentKey.projectChild(
        _projectKey,
        DatabaseCollection.mediaTickets,
        first.mediaId!,
      );
      media.onDiscard = (id) {
        expect(id, first.mediaId);
        expect(database.records[first.key]!['mediaId'], isNot(id));
        expect(database.records[ticket]!['mediaState'], 'retired');
      };
      expect(
        await repository.save(
          project: await readProject(),
          slot: 'cover',
          note: '',
          previous: first,
          image: image,
          clearImage: false,
          onProgress: (_) {},
        ),
        isTrue,
      );
      expect(database.records[ticket]!['mediaState'], 'cleaned');
      expect(media.staged, hasLength(1));
    },
  );

  test(
    'upload and metadata failures leave no visible entry and cleanup can retry',
    () async {
      final image = ProjectImage.fromBytes(_png);
      media.failUpload = true;
      await expectLater(
        repository.save(
          project: await readProject(),
          slot: 'cover',
          note: '',
          previous: null,
          image: image,
          clearImage: false,
          onProgress: (_) {},
        ),
        throwsA(isA<ProjectMediaFailure>()),
      );
      expect(media.staged, isEmpty);

      media.failUpload = false;
      media.failRemoval = true;
      database.rejectNextCreate = DatabaseCollection.projectCover;
      await expectLater(
        repository.save(
          project: await readProject(),
          slot: 'cover',
          note: '',
          previous: null,
          image: image,
          clearImage: false,
          onProgress: (_) {},
        ),
        throwsA(isA<DatabaseFailure>()),
      );
      expect((await repository.readCover(_projectKey)).value, isNull);
      expect(media.staged, hasLength(1));
      media.failRemoval = false;
      expect(await repository.retryCleanup(await readProject()), isTrue);
      expect(media.staged, isEmpty);
    },
  );
}
