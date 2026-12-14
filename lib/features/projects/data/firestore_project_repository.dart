import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../domain/project_record.dart';
import '../domain/project_repository.dart';
import '../domain/project_structure.dart';
import 'trusted_project_structure.dart';

final class FirestoreProjectRepository implements ProjectRepository {
  FirestoreProjectRepository(this._database, this._scope, {this._trusted});

  final DatabaseHelper _database;
  final DatabaseAccountScope _scope;
  final TrustedProjectStructure? _trusted;

  @override
  Future<String> createProject(ProjectDraft draft, {String? requestId}) =>
      _scope.run(() async {
        if (draft.structure?.hasChecks ?? false) {
          throw const DatabaseFailure(DatabaseIssue.invalidArgument);
        }
        final owner = DocumentKey(DatabaseCollection.users, _scope.uid);
        final key = DocumentKey.standaloneProject(
          owner,
          requestId ?? newProjectRequestId(),
        );
        if (!(draft.structure?.fitsLegacyEnvelope ?? true) &&
            _trusted != null) {
          await _command(
            'create',
            key.id,
            fields: {'draft': draft.toVersionedDraft()},
          );
          return key.id;
        }
        await _database.create(key, {
          'ownerUid': owner.id,
          'origin': ProjectOrigin.original.name,
          'progressStatus': ProjectProgress.notStarted.wireValue,
          'completedSteps': 0,
          'totalSteps': 0,
          ...draft.toValidatedMap(),
        });
        return key.id;
      });

  @override
  Future<DatabaseRead<ProjectRecord>> readProject(String projectId) =>
      _scope.run(() async {
        final read = await _database.read(_key(projectId));
        final metadata = read.map(_owned);
        final record = metadata.value;
        if (record == null || !record.hasVersionedStructure) return metadata;
        final structure = ProjectStructure.fromVersioned(
          await _command('read', projectId, revision: record.revision),
        );
        return read.map(
          (document) => ProjectRecord.fromDocument(
            document,
            versionedStructure: structure,
          ),
        );
      });

  @override
  Future<DatabasePage<ProjectRecord>> readMyProjects({
    int limit = 20,
    DatabaseCursor? after,
  }) => _scope.run(() async {
    final page = await _database.query(
      DatabaseQuery(
        DatabaseCollection.projects,
        filters: [
          (
            field: DatabaseField.ownerUid,
            comparison: DatabaseComparison.equal,
            value: _scope.uid,
          ),
        ],
        orderBy: const [(field: DatabaseField.updatedAt, descending: true)],
        limit: limit,
      ),
      after: after,
    );
    return page.map(_owned);
  });

  @override
  Future<void> updateProject(
    String projectId,
    ProjectDraft draft, {
    required int expectedRevision,
  }) => _scope.run(() async {
    if (_trusted != null &&
        (!(draft.structure?.fitsLegacyEnvelope ?? true) ||
            await _hasVersionedStructure(projectId))) {
      await _command(
        'save',
        projectId,
        revision: expectedRevision,
        fields: {'draft': draft.toVersionedDraft()},
      );
      return;
    }
    await _database.update(
      _key(projectId),
      draft.toValidatedMap(),
      expectedRevision: expectedRevision,
    );
  });

  @override
  Future<void> setStepChecked(
    ProjectRecord project,
    String stepId,
    bool checked,
  ) => _scope.run(() async {
    _requireEditable(project);
    if (project.hasVersionedStructure) {
      await _command(
        'check',
        project.key.id,
        revision: project.revision,
        fields: {'stepId': stepId, 'checked': checked},
      );
      return;
    }
    final structure = project.structure;
    if (structure == null) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    final updated = structure.withStepCheck(stepId, checked);
    return _writeProgress(project, {
      'tutorial': updated.tutorialFields(),
      ...projectProgressFields(updated),
    });
  });

  @override
  Future<void> completeProject(ProjectRecord project) => _scope.run(() async {
    _requireEditable(project);
    if (project.hasVersionedStructure) {
      await _command('complete', project.key.id, revision: project.revision);
      return;
    }
    if (project.totalSteps == 0) {
      throw const DatabaseFailure(DatabaseIssue.emptyChecklist);
    }
    if (project.completedSteps != project.totalSteps) {
      throw const DatabaseFailure(DatabaseIssue.incompleteChecklist);
    }
    return _writeProgress(project, {
      'progressStatus': ProjectProgress.completed.wireValue,
    });
  });

  @override
  Future<void> reopenProject(ProjectRecord project) => _scope.run(() async {
    if (project.owner.id != _scope.uid ||
        !project.isStandalone ||
        project.progress != ProjectProgress.completed) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    if (project.hasVersionedStructure) {
      await _command('reopen', project.key.id, revision: project.revision);
      return;
    }
    return _writeProgress(project, {
      'progressStatus': ProjectProgress.inProgress.wireValue,
    });
  });

  void _requireEditable(ProjectRecord project) {
    if (project.owner.id != _scope.uid || !project.canEdit) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
  }

  Future<void> _writeProgress(
    ProjectRecord project,
    Map<String, Object?> fields,
  ) =>
      _database.update(project.key, fields, expectedRevision: project.revision);

  @override
  Future<void> deleteProject(
    String projectId, {
    required int expectedRevision,
  }) => _scope.run(() async {
    if (await _hasVersionedStructure(projectId)) {
      await _command('delete', projectId, revision: expectedRevision);
      return;
    }
    await _database.delete(_key(projectId), expectedRevision: expectedRevision);
  });

  Future<bool> _hasVersionedStructure(String id) async =>
      _trusted != null &&
      (await _database.read(
            _key(id),
          )).map(_owned).value?.hasVersionedStructure ==
          true;

  Future<Map<String, Object?>> _command(
    String operation,
    String projectId, {
    int? revision,
    Map<String, Object?> fields = const {},
  }) {
    final trusted = _trusted;
    if (trusted == null) throw const DatabaseFailure(DatabaseIssue.unavailable);
    return trusted.run(
      uid: _scope.uid,
      operation: operation,
      projectId: projectId,
      revision: revision,
      fields: fields,
    );
  }

  DocumentKey _key(String id) => DocumentKey(DatabaseCollection.projects, id);

  ProjectRecord _owned(DatabaseDocument document) {
    final project = ProjectRecord.fromDocument(document);
    if (project.owner.id != _scope.uid) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    return project;
  }
}
