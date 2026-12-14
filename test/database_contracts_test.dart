import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dart_application/core/database/database_helper.dart';
import 'package:dart_application/core/database/database_providers.dart';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/core/database/firestore_database_helper.dart';
import 'package:dart_application/core/firebase/firebase_environment.dart';
import 'package:dart_application/core/firebase/firebase_services.dart';
import 'package:dart_application/features/profile/domain/user_record.dart';
import 'package:dart_application/features/profile/domain/user_repository.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/features/projects/domain/project_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _failure(DatabaseIssue issue) =>
    isA<DatabaseFailure>().having((failure) => failure.issue, 'issue', issue);

final _owner = DocumentKey(DatabaseCollection.users, 'fixture-owner');
final _project = DocumentKey(DatabaseCollection.projects, 'fixture-project');

Map<String, Object?> _metadata() => {
  'schemaVersion': 1,
  'createdAt': DateTime.utc(2026, 12, 13),
  'updatedAt': DateTime.utc(2026, 12, 13, 1),
};

Map<String, Object?> _profileFields() => {
  ..._metadata(),
  'displayName': 'Synthetic member',
  'lastWorkspace': 'education',
  'accountStatus': 'active',
  'bio': 'Fixture profile',
};

Map<String, Object?> _projectFields() => {
  ..._metadata(),
  'ownerUid': _owner.id,
  'title': 'Reused planter',
  'description': '',
  'origin': 'original',
  'revision': 2,
  'progressStatus': 'in_progress',
  'completedSteps': 1,
  'totalSteps': 3,
};

class _FirestoreFixture extends Fake implements FirebaseFirestore {}

class _AuthFixture extends Fake implements FirebaseAuth {
  _AuthFixture(this.users);

  final Stream<User?> users;


  @override
  Stream<User?> authStateChanges() => users;
}

class _UserFixture extends Fake implements User {
  _UserFixture(this.uid);

  @override
  final String uid;
}

class _DatabaseFixture extends Fake implements DatabaseHelper {
  final result = Completer<DatabaseRead<DatabaseDocument>>();
  DocumentKey? lastRead;

  @override
  Future<DatabaseRead<DatabaseDocument>> read(
    DocumentKey key, {
    DatabaseReadSource source = DatabaseReadSource.server,
  }) {
    lastRead = key;
    expect(source, DatabaseReadSource.server);
    return result.future;
  }
}

/// Test-only consumer of the contract. Production persistence is a later task.
class _ProjectRepositoryFixture extends Fake implements ProjectRepository {
  _ProjectRepositoryFixture(this.database, this.scope);

  final DatabaseHelper database;
  final DatabaseAccountScope scope;

  @override
  Future<DatabaseRead<ProjectRecord>> readProject(String projectId) =>
      scope.run(() async {
        final result = await database.read(
          DocumentKey(DatabaseCollection.projects, projectId),
        );
        final record = result.map(ProjectRecord.fromDocument);
        if (record.value != null && record.value!.owner.id != scope.uid) {
          throw const DatabaseFailure(DatabaseIssue.permissionDenied);
        }
        return record;
      });
}

void main() {
  test(
    'user and project records round-trip and share the UID relationship',
    () {
      final user = UserRecord.fromMap(_owner, _profileFields());
      final project = ProjectRecord.fromMap(_project, _projectFields());

      expect(user.lastWorkspace, WorkspacePreference.education);
      expect(project.owner, user.key);
      expect(project.progress, ProjectProgress.inProgress);
      expect(project.metadata.updatedAt!.isUtc, isTrue);
      expect(project.revision, 2);
      expect(project.description, isEmpty);
      expect(user.toMap(), _profileFields());
      expect(project.toMap(), _projectFields());
    },
  );

  test(
    'record contracts reject wrong collection, missing ownership, enums and invalid counters',
    () {
      expect(
        () => UserRecord.fromMap(_project, _profileFields()),
        throwsA(_failure(DatabaseIssue.malformedRecord)),
      );
      expect(
        () => UserRecord.fromMap(_owner, {
          ..._profileFields(),
          'lastWorkspace': 'teaching',
        }),
        throwsA(_failure(DatabaseIssue.malformedRecord)),
      );
      expect(
        () =>
            UserRecord.fromMap(_owner, _profileFields()..remove('displayName')),
        throwsA(_failure(DatabaseIssue.malformedRecord)),
      );
      for (final overrides in <Map<String, Object?>>[
        {'ownerUid': null},
        {'ownerUid': 'users/fixture-owner'},
        {'origin': 'other'},
        {'progressStatus': 'done'},
        {'completedSteps': 4},
        {'totalSteps': -1},
        {'revision': 2.0},
        {'revision': 0},
      ]) {
        expect(
          () => ProjectRecord.fromMap(_project, {
            ..._projectFields(),
            ...overrides,
          }),
          throwsA(_failure(DatabaseIssue.malformedRecord)),
          reason: overrides.toString(),
        );
      }
    },
  );

  test(
    'timestamps, pending writes and unsupported schema versions stay distinct',
    () {
      final pending = {
        ..._projectFields(),
        'createdAt': null,
        'updatedAt': null,
      };
      expect(
        () => ProjectRecord.fromMap(_project, pending),
        throwsA(_failure(DatabaseIssue.malformedRecord)),
      );
      final record = ProjectRecord.fromDocument(
        DatabaseDocument(
          _project,
          pending,
          const DatabaseMetadata(isFromCache: false, hasPendingWrites: true),
        ),
      );
      expect(record.metadata.createdAt, isNull);

      for (final fields in [
        {..._projectFields(), 'updatedAt': DateTime.utc(2025)},
        {..._projectFields(), 'schemaVersion': 2},
        _projectFields()..remove('createdAt'),
      ]) {
        expect(
          () => ProjectRecord.fromMap(_project, fields),
          throwsA(_failure(DatabaseIssue.malformedRecord)),
        );
      }
    },
  );

  test('draft and profile patch maps omit protected fields', () {
    expect(const ProjectDraft(title: '', description: 'Incomplete').toMap(), {
      'title': '',
      'description': 'Incomplete',
    });
    expect(
      const UserProfilePatch(
        bio: '',
        lastWorkspace: WorkspacePreference.community,
      ).toMap(),
      {'bio': '', 'lastWorkspace': 'community'},
    );
  });

  test('client draft IDs are scoped to a user and validate the suffix', () {
    expect(
      DocumentKey.standaloneProject(_owner, 'synthetic_1').id,
      '${_owner.id}~synthetic_1',
    );
    for (final suffix in ['', 'path/child', 'two~parts', 'line\n']) {
      expect(
        () => DocumentKey.standaloneProject(_owner, suffix),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
    }
    expect(
      () => DocumentKey.standaloneProject(_project, 'synthetic_1'),
      throwsA(_failure(DatabaseIssue.invalidArgument)),
    );
  });

  test('document keys and unbounded or malformed query plans are rejected', () {
    for (final id in ['', '   ', '.', '..', '__system__', 'user/project']) {
      expect(
        () => DocumentKey(DatabaseCollection.users, id),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
    }
    for (final limit in [0, 101]) {
      expect(
        () => DatabaseQuery(DatabaseCollection.projects, limit: limit),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
    }
    expect(
      () => DatabaseQuery(
        DatabaseCollection.users,
        filters: [
          (
            field: DatabaseField.ownerUid,
            comparison: DatabaseComparison.equal,
            value: 'fixture',
          ),
        ],
      ),
      throwsA(_failure(DatabaseIssue.invalidArgument)),
    );
    expect(
      () => DatabaseQuery(
        DatabaseCollection.projects,
        filters: [
          (
            field: DatabaseField.revision,
            comparison: DatabaseComparison.greaterThan,
            value: 1,
          ),
        ],
      ),
      throwsA(_failure(DatabaseIssue.invalidArgument)),
    );
    expect(
      () => DatabaseQuery(
        DatabaseCollection.projects,
        orderBy: [
          (field: DatabaseField.title, descending: false),
          (field: DatabaseField.title, descending: true),
        ],
      ),
      throwsA(_failure(DatabaseIssue.invalidArgument)),
    );
  });

  test(
    'helper wires to injected Firebase services and prototype mode yields no database',
    () async {
      final prototype = ProviderContainer(
        overrides: [
          firebaseEnvironmentProvider.overrideWithValue(
            const FirebaseEnvironment(selection: 'prototype'),
          ),
        ],
      );
      addTearDown(prototype.dispose);
      final prototypeScope = prototype.listen(
        databaseAccountScopeProvider,
        (_, _) {},
      );
      addTearDown(prototypeScope.close);
      await expectLater(
        prototype.read(databaseHelperProvider.future),
        throwsA(_failure(DatabaseIssue.unavailable)),
      );
      expect(await prototype.read(databaseUidProvider.future), isNull);

      final container = ProviderContainer(
        overrides: [
          firebaseServicesProvider.overrideWith(
            (_) async => FirebaseServices(
              auth: _AuthFixture(Stream<User?>.value(_UserFixture(_owner.id))),
              firestore: _FirestoreFixture(),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final scope = container.listen(databaseAccountScopeProvider, (_, _) {});
      addTearDown(scope.close);

      expect(
        await container.read(databaseHelperProvider.future),
        isA<FirestoreDatabaseHelper>(),
      );
      expect(await container.read(databaseUidProvider.future), _owner.id);
      expect(container.read(databaseAccountScopeProvider)!.uid, _owner.id);
    },
  );

  test(
    'scoped repository accepts an injected fake and returns typed async record data',
    () async {
      final fake = _DatabaseFixture();
      final repository = FutureProvider<ProjectRepository>((ref) async {
        final scope = ref.watch(databaseAccountScopeProvider)!;
        return _ProjectRepositoryFixture(
          await ref.watch(databaseHelperProvider.future),
          scope,
        );
      });
      final container = ProviderContainer(
        overrides: [
          databaseUidProvider.overrideWith((_) => Stream.value(_owner.id)),
          databaseHelperProvider.overrideWith((_) async => fake),
        ],
      );
      addTearDown(container.dispose);
      final scope = container.listen(databaseAccountScopeProvider, (_, _) {});
      addTearDown(scope.close);

      await container.read(databaseUidProvider.future);
      final pending = (await container.read(
        repository.future,
      )).readProject(_project.id);
      expect(fake.lastRead, _project);
      const server = DatabaseMetadata(
        isFromCache: false,
        hasPendingWrites: false,
      );
      fake.result.complete(
        DatabaseRead(
          value: DatabaseDocument(_project, _projectFields(), server),
          metadata: server,
        ),
      );
      final read = await pending;
      expect(read.metadata.isServerConfirmed, isTrue);
      expect(read.value!.owner, _owner);
    },
  );

  test(
    'scope expires on account change and discards a delayed result',
    () async {
      final identities = StreamController<String?>();
      final container = ProviderContainer(
        overrides: [databaseUidProvider.overrideWith((_) => identities.stream)],
      );
      final watch = container.listen(databaseAccountScopeProvider, (_, _) {});
      addTearDown(() async {
        watch.close();
        container.dispose();
        await identities.close();
      });

      identities.add(_owner.id);
      await container.read(databaseUidProvider.future);
      await container.pump();
      final first = container.read(databaseAccountScopeProvider)!;
      final delayed = Completer<String>();
      final request = first.run(() => delayed.future);
      final stale = expectLater(
        request,
        throwsA(_failure(DatabaseIssue.accountChanged)),
      );

      identities.add('other-owner');
      await Future<void>.delayed(Duration.zero);
      await container.pump();
      final second = container.read(databaseAccountScopeProvider)!;
      expect(second.uid, 'other-owner');
      expect(identical(first, second), isFalse);
      delayed.complete('old account result');
      await stale;

      identities.add(null);
      await Future<void>.delayed(Duration.zero);
      await container.pump();
      expect(container.read(databaseAccountScopeProvider), isNull);
      var invoked = false;
      await expectLater(
        second.run(() async {
          invoked = true;
        }),
        throwsA(_failure(DatabaseIssue.accountChanged)),
      );
      expect(invoked, isFalse);
    },
  );

  test('signing back in as the same UID acquires a fresh scope', () async {
    final identities = StreamController<String?>();
    final container = ProviderContainer(
      overrides: [databaseUidProvider.overrideWith((_) => identities.stream)],
    );
    final subscription = container.listen(databaseUidProvider, (_, _) {});
    addTearDown(() async {
      subscription.close();
      container.dispose();
      await identities.close();
    });

    identities.add(_owner.id);
    await container.read(databaseUidProvider.future);
    final earlier = container.read(databaseAccountScopeProvider)!;
    identities.add(null);
    await Future<void>.delayed(Duration.zero);
    identities.add(_owner.id);
    await Future<void>.delayed(Duration.zero);

    final restored = container.read(databaseAccountScopeProvider)!;
    expect(restored, isNot(same(earlier)));
    expect(await restored.run(() async => restored.uid), _owner.id);
    await expectLater(
      earlier.run(() async => earlier.uid),
      throwsA(_failure(DatabaseIssue.accountChanged)),
    );
  });
}

