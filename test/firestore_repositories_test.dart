import 'package:dart_application/core/database/database_helper.dart';
import 'package:dart_application/core/database/database_providers.dart';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/profile/data/firestore_user_repository.dart';
import 'package:dart_application/features/profile/domain/user_repository.dart';
import 'package:dart_application/features/projects/data/firestore_project_repository.dart';
import 'package:dart_application/features/projects/domain/project_repository.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/features/projects/domain/project_structure.dart';
import 'package:flutter_test/flutter_test.dart';

const _owner = 'synthetic-owner';
const _server = DatabaseMetadata(isFromCache: false, hasPendingWrites: false);
const _draft = ProjectDraft(
  title: '  Recycled tray  ',
  description: '  Cardboard  ',
);

Matcher _failure(DatabaseIssue issue) =>
    isA<DatabaseFailure>().having((failure) => failure.issue, 'issue', issue);

class _Cursor implements DatabaseCursor {}

class _Database extends Fake implements DatabaseHelper {
  final documents = <DocumentKey, DatabaseDocument>{};
  DatabaseQuery? lastQuery;
  DatabaseCursor? cursorUsed;
  final nextCursor = _Cursor();
  DatabaseReadSource? readSource;
  DatabaseMetadata metadata = _server;

  @override
  Future<void> create(DocumentKey key, Map<String, Object?> fields) async {
    if (documents.containsKey(key)) {
      throw const DatabaseFailure(DatabaseIssue.alreadyExists);
    }
    final now = DateTime.utc(2026);
    documents[key] = DatabaseDocument(key, {
      ...fields,
      'schemaVersion': 1,
      'createdAt': now,
      'updatedAt': now,
      if (key.collection == DatabaseCollection.projects) 'revision': 1,
    }, metadata);
  }

  @override
  Future<DatabaseRead<DatabaseDocument>> read(
    DocumentKey key, {
    DatabaseReadSource source = DatabaseReadSource.server,
  }) async {
    readSource = source;
    return DatabaseRead(value: documents[key], metadata: metadata);
  }

  @override
  Future<DatabasePage<DatabaseDocument>> query(
    DatabaseQuery query, {
    DatabaseReadSource source = DatabaseReadSource.server,
    DatabaseCursor? after,
  }) async {
    readSource = source;
    lastQuery = query;
    cursorUsed = after;
    return DatabasePage(
      records: documents.values
          .where((record) => record.key.collection == query.collection)
          .toList(),
      metadata: metadata,
      nextCursor: nextCursor,
    );
  }

  @override
  Future<void> update(
    DocumentKey key,
    Map<String, Object?> fields, {
    int? expectedRevision,
  }) async {
    final document = documents[key]!;
    if (document.fields['revision'] != expectedRevision) {
      throw const DatabaseFailure(DatabaseIssue.conflict);
    }
    documents[key] = DatabaseDocument(key, {
      ...document.fields,
      ...fields,
      if (expectedRevision != null) 'revision': expectedRevision + 1,
    }, metadata);
  }

  @override
  Future<void> delete(DocumentKey key, {int? expectedRevision}) async {
    if (documents[key]!.fields['revision'] != expectedRevision) {
      throw const DatabaseFailure(DatabaseIssue.conflict);
    }
    documents.remove(key);
  }
}

void main() {
  late _Database database;
  late FirestoreProjectRepository projects;
  late FirestoreUserRepository users;
  String? currentUid;
  setUp(() {
    currentUid = _owner;
    database = _Database();
    final scope = DatabaseAccountScope.forCurrentUid(_owner, () => currentUid);
    projects = FirestoreProjectRepository(database, scope);
    users = FirestoreUserRepository(database, scope);
  });

  test(
    'a profile is created once at the Firebase UID and patched with permitted fields',
    () async {
      final user = await users.ensureMyProfile('Synthetic creator');
      expect(user.key, DocumentKey(DatabaseCollection.users, _owner));
      expect(user.displayName, 'Synthetic creator');
      expect(
        (await users.ensureMyProfile('Replacement name')).displayName,
        user.displayName,
      );
      await users.updateMyProfile(
        const UserProfilePatch(bio: 'Upcycling ideas'),
      );
      final profile = await users.readMyProfile();
      expect(profile.metadata.isServerConfirmed, isTrue);
      expect(profile.value!.bio, 'Upcycling ideas');
      expect(profile.value!.accountStatus, 'active');
      expect(database.readSource, DatabaseReadSource.server);
    },
  );

  test(
    'create uses a stable request ID, UID ownership and only approved initial fields',
    () async {
      final id = await projects.createProject(_draft, requestId: 'fixture');
      expect(id, '$_owner~fixture');
      final project = (await projects.readProject(id)).value!;
      expect(project.owner, DocumentKey(DatabaseCollection.users, _owner));
      expect(project.title, 'Recycled tray');
      expect(project.description, 'Cardboard');
      expect(project.revision, 1);
      expect(project.isStandaloneDraft, isTrue);
      await expectLater(
        projects.createProject(_draft, requestId: 'fixture'),
        throwsA(_failure(DatabaseIssue.alreadyExists)),
      );
      expect(database.documents, hasLength(1));
    },
  );

  test(
    'the owner query carries the approved order, bounds, cursor and read metadata',
    () async {
      await projects.createProject(_draft);
      final first = await projects.readMyProjects(limit: 1);
      expect(first.records.single.owner.id, _owner);
      expect(first.metadata, _server);
      final query = database.lastQuery!;
      expect(query.limit, 1);
      expect(query.filters.single, (
        field: DatabaseField.ownerUid,
        comparison: DatabaseComparison.equal,
        value: _owner,
      ));
      expect(query.orderBy.single, (
        field: DatabaseField.updatedAt,
        descending: true,
      ));
      database.metadata = const DatabaseMetadata(
        isFromCache: true,
        hasPendingWrites: false,
      );
      final next = await projects.readMyProjects(after: first.nextCursor);
      expect(database.cursorUsed, same(database.nextCursor));
      expect(next.metadata.isServerConfirmed, isFalse);
    },
  );

  test(
    'validated edits and deletes forward expected revisions and propagate conflicts',
    () async {
      final id = await projects.createProject(_draft);
      const invalid = ProjectDraft(title: '   ', description: '');
      await expectLater(
        projects.updateProject(id, invalid, expectedRevision: 1),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
      const edited = ProjectDraft(title: 'Edited tray', description: '');
      await projects.updateProject(id, edited, expectedRevision: 1);
      await expectLater(
        projects.updateProject(id, _draft, expectedRevision: 1),
        throwsA(_failure(DatabaseIssue.conflict)),
      );
      await expectLater(
        projects.deleteProject(id, expectedRevision: 1),
        throwsA(_failure(DatabaseIssue.conflict)),
      );
      final project = (await projects.readProject(id)).value!;
      expect(project.revision, 2);
      expect(project.title, 'Edited tray');
      await projects.deleteProject(id, expectedRevision: 2);
      expect((await projects.readProject(id)).value, isNull);
    },
  );

  test(
    'foreign records and a repository retained after UID change fail safely',
    () async {
      final foreign = FirestoreProjectRepository(
        database,
        DatabaseAccountScope.forCurrentUid('another', () => 'another'),
      );
      final id = await foreign.createProject(_draft);
      await expectLater(
        projects.readProject(id),
        throwsA(_failure(DatabaseIssue.permissionDenied)),
      );
      currentUid = 'another';
      await expectLater(
        projects.createProject(_draft),
        throwsA(_failure(DatabaseIssue.accountChanged)),
      );
      await expectLater(
        users.readMyProfile(),
        throwsA(_failure(DatabaseIssue.accountChanged)),
      );
      expect(database.documents, hasLength(1));
    },
  );

  test(
    'managed projects are readable without presenting draft mutation eligibility',
    () async {
      final id = await projects.createProject(_draft);
      final key = DocumentKey(DatabaseCollection.projects, id);
      final original = database.documents[key]!;
      database.documents[key] = DatabaseDocument(key, {
        ...original.fields,
        'assignmentId': 'synthetic-assignment',
      }, _server);
      expect(
        (await projects.readProject(id)).value!.isStandaloneDraft,
        isFalse,
      );
    },
  );

  final content = ProjectStructure(
    materials: const [
      ProjectMaterial(name: 'Cardboard', quantity: 1.5, unit: 'sheets'),
    ],
    tools: const [ProjectTool('Scissors')],
    steps: const [
      ProjectStep(
        id: 'fold',
        title: 'Fold',
        instruction: 'Make the first crease.',
        isRequired: true,
      ),
      ProjectStep(
        id: 'tape',
        title: 'Tape',
        instruction: 'Secure both corners.',
        isRequired: true,
      ),
      ProjectStep(
        id: 'label',
        title: 'Label',
        instruction: 'Add a label.',
        isRequired: false,
      ),
    ],
  );

  test(
    'legacy reads stay empty and edits serialize stable step order, materials and tools',
    () async {
      final id = await projects.createProject(_draft);
      expect((await projects.readProject(id)).value!.structure, isNull);
      final reordered = ProjectStructure(
        materials: content.materials,
        tools: content.tools,
        steps: content.steps.reversed,
      );
      await projects.updateProject(
        id,
        ProjectDraft(
          title: 'Folded tray',
          description: 'Synthetic draft',
          structure: reordered,
        ),
        expectedRevision: 1,
      );
      final record = (await projects.readProject(id)).value!;
      expect(record.structure!.steps.map((step) => step.id), [
        'label',
        'tape',
        'fold',
      ]);
      expect(record.structure!.materials.single.quantity, 1.5);
      expect(record.structure!.materials.single.unit, 'sheets');
      expect(record.structure!.tools.single.name, 'Scissors');
      expect(record.totalSteps, 2);
      expect(record.isStandaloneDraft, isTrue);
      expect(
        ProjectRecord.fromMap(record.key, record.toMap()).toMap(),
        record.toMap(),
      );
    },
  );

  test('invalid structure is rejected before a database write', () async {
    for (final invalid in [
      ProjectStructure(
        materials: const [
          ProjectMaterial(name: 'Cardboard', quantity: 0, unit: 'sheets'),
        ],
        tools: [],
        steps: [],
      ),
      ProjectStructure(
        materials: [],
        tools: [],
        steps: [content.steps.first, content.steps.first],
      ),
      ProjectStructure(
        materials: [],
        tools: List.filled(
          ProjectStructure.maxEntries + 1,
          const ProjectTool('Scissors'),
        ),
        steps: [],
      ),
      ProjectStructure(
        materials: [],
        tools: [],
        steps: [
          const ProjectStep(
            id: 'bad/id',
            title: 'Fold',
            instruction: ' ',
            isRequired: true,
          ),
        ],
      ),
    ]) {
      await expectLater(
        projects.createProject(
          ProjectDraft(
            title: 'Synthetic invalid project',
            description: '',
            structure: invalid,
          ),
        ),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
    }
    expect(database.documents, isEmpty);
  });

  test(
    'optional checks do not contribute to progress, and reopening keeps required checks',
    () async {
      final id = await projects.createProject(
        ProjectDraft(
          title: 'Synthetic tray',
          description: '',
          structure: content,
        ),
      );
      var record = (await projects.readProject(id)).value!;
      expect(record.progress, ProjectProgress.notStarted);
      expect(record.fractionComplete, 0);
      await projects.setStepChecked(record, 'label', true);
      record = (await projects.readProject(id)).value!;
      expect(record.progress, ProjectProgress.notStarted);
      expect(record.completedSteps, 0);
      expect(record.isStandaloneDraft, isFalse);
      await projects.setStepChecked(record, 'fold', true);
      final halfway = (await projects.readProject(id)).value!;
      expect(halfway.fractionComplete, .5);
      expect(halfway.progress, ProjectProgress.inProgress);
      await expectLater(
        projects.completeProject(halfway),
        throwsA(_failure(DatabaseIssue.incompleteChecklist)),
      );
      await projects.setStepChecked(halfway, 'tape', true);
      await expectLater(
        projects.setStepChecked(halfway, 'fold', false),
        throwsA(_failure(DatabaseIssue.conflict)),
      );
      final ready = (await projects.readProject(id)).value!;
      expect(ready.fractionComplete, 1);
      expect(ready.progress, ProjectProgress.inProgress);
      await projects.completeProject(ready);
      final closed = (await projects.readProject(id)).value!;
      expect(closed.progress, ProjectProgress.completed);
      expect(closed.canEdit, isFalse);
      await expectLater(
        projects.setStepChecked(closed, 'fold', false),
        throwsA(_failure(DatabaseIssue.permissionDenied)),
      );
      await projects.reopenProject(closed);
      final reopened = (await projects.readProject(id)).value!;
      expect(reopened.progress, ProjectProgress.inProgress);
      expect(
        reopened.structure!.tutorialFields(),
        closed.structure!.tutorialFields(),
      );
      expect(reopened.revision, closed.revision + 1);
    },
  );

  test('empty or optional-only checklists cannot complete', () async {
    for (final structure in [
      null,
      ProjectStructure(materials: [], tools: [], steps: [content.steps.last]),
    ]) {
      final id = await projects.createProject(
        ProjectDraft(
          title: 'Synthetic incomplete',
          description: '',
          structure: structure,
        ),
      );
      final record = (await projects.readProject(id)).value!;
      await expectLater(
        projects.completeProject(record),
        throwsA(_failure(DatabaseIssue.emptyChecklist)),
      );
      expect((await projects.readProject(id)).value!.revision, 1);
    }
  });

  test(
    'read codec rejects counters that disagree with the stored checklist',
    () async {
      final id = await projects.createProject(
        ProjectDraft(
          title: 'Synthetic tray',
          description: '',
          structure: content,
        ),
      );
      final record = (await projects.readProject(id)).value!;
      expect(
        () => ProjectRecord.fromMap(record.key, {
          ...record.toMap(),
          'totalSteps': 0,
        }),
        throwsA(_failure(DatabaseIssue.malformedRecord)),
      );
      expect(
        () => ProjectRecord.fromMap(record.key, {
          ...record.toMap(),
          'progressStatus': 'completed',
        }),
        throwsA(_failure(DatabaseIssue.malformedRecord)),
      );
    },
  );
}
