import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/database/database_types.dart';
import '../projects/domain/project_record.dart';
import '../projects/domain/project_repository.dart';
import '../projects/domain/project_structure.dart';
import 'storage_stub.dart' if (dart.library.js_interop) 'storage_web.dart';

const demoUid = 'demo-maker';

/// One browser-local document. The local repository is authoritative in this
/// environment. It has no remote cache, pending writes or sync worker.
final class DemoProjects implements ProjectRepository {
  DemoProjects([this._load = loadDemo, this._save = saveDemo]) {
    try {
      _snapshot = _load();
      if (_snapshot == null) {
        _save(null); // Also detect denied writes.
      } else {
        final rows = (jsonDecode(_snapshot!) as List).map(
          (row) => _decode(row),
        );
        _projects = {for (final p in rows) p.key.id: p};
      }
    } on Object {
      persistent.value = false;
    }
  }

  final String? Function() _load;
  final void Function(String?) _save;
  final persistent = ValueNotifier(true);
  Map<String, ProjectRecord> _projects = {};
  String? _snapshot;
  static const _metadata = DatabaseMetadata(
    isFromCache: false,
    hasPendingWrites: false,
  );

  static Map<String, Object?> _encode(ProjectRecord project) {
    final structure = project.structure!;
    return {
      'id': project.key.id,
      'title': project.title,
      'description': project.description,
      'created': project.metadata.createdAt!.toIso8601String(),
      'updated': project.metadata.updatedAt!.toIso8601String(),
      'revision': project.revision,
      'completed': project.progress == ProjectProgress.completed,
      'content': {
        ...structure.toVersionedDraft(),
        'steps': [
          for (final s in structure.steps)
            {
              'id': s.id,
              ...s.toMap(),
              'isRequired': s.isRequired,
              'isChecked': s.isChecked,
            },
        ],
      },
    };
  }

  static ProjectRecord _decode(Map<String, dynamic> row) {
    final content = ProjectStructure.fromVersioned(row['content']);
    final id = row['id'] as String;
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(id)) {
      throw const DatabaseFailure(DatabaseIssue.malformedRecord);
    }
    return _record(
      id,
      ProjectDraft(
        title: row['title'],
        description: row['description'],
        structure: content,
      ),
      row['revision'],
      DateTime.parse(row['created']),
      DateTime.parse(row['updated']),
      row['completed'],
    );
  }

  static ProjectRecord _record(
    String id,
    ProjectDraft draft,
    int revision,
    DateTime created,
    DateTime updated,
    bool completed,
  ) {
    final structure = draft.structure ?? ProjectStructure.empty;
    final fields = draft.toVersionedDraft();
    return ProjectRecord.fromMap(DocumentKey(DatabaseCollection.projects, id), {
      'schemaVersion': DatabaseSchema.version,
      'ownerUid': demoUid,
      'origin': 'original',
      'title': fields['title'],
      'description': fields['description'],
      'revision': revision,
      'createdAt': created,
      'updatedAt': updated,
      'structureVersion': 2,
      'structureCount': structure.entryCount,
      'structureHasChecks': structure.hasChecks,
      ...projectProgressFields(structure),
      if (completed) 'progressStatus': ProjectProgress.completed.wireValue,
    }, versionedStructure: structure);
  }

  void _commit(Map<String, ProjectRecord> next) {
    if (persistent.value) {
      try {
        // Avoid silently overwriting changes made in another tab.
        if (_load() != _snapshot) {
          throw const DatabaseFailure(DatabaseIssue.conflict);
        }
        final encoded = next.isEmpty
            ? null
            : jsonEncode(next.values.map(_encode).toList());
        _save(encoded);
        _snapshot = encoded;
      } on DatabaseFailure {
        rethrow;
      } on Object {
        // A denied write or full quota never implies a successful durable save.
        persistent.value = false;
      }
    }
    _projects = next;
  }

  void reset() {
    try {
      _save(null);
      _snapshot = null;
      persistent.value = true;
    } on Object {
      persistent.value = false;
    }
    _projects = {};
  }

  @override
  Future<String> createProject(ProjectDraft draft, {String? requestId}) async {
    final id = requestId ?? newProjectRequestId();
    if (_projects.containsKey(id)) {
      throw const DatabaseFailure(DatabaseIssue.alreadyExists);
    }
    final now = DateTime.now().toUtc();
    _commit({id: _record(id, draft, 1, now, now, false), ..._projects});
    return id;
  }

  @override
  Future<DatabaseRead<ProjectRecord>> readProject(String projectId) async =>
      DatabaseRead(value: _projects[projectId], metadata: _metadata);

  @override
  Future<DatabasePage<ProjectRecord>> readMyProjects({
    int limit = 20,
    DatabaseCursor? after,
  }) async {
    final start = after == null ? 0 : (after as _Offset).start;
    final projects = _projects.values.skip(start).take(limit).toList();
    final end = start + projects.length;
    return DatabasePage(
      records: projects,
      metadata: _metadata,
      nextCursor: end < _projects.length ? _Offset(end) : null,
    );
  }

  ProjectRecord _current(String id, int revision, {bool reopening = false}) {
    final p = _projects[id];
    if (p == null) throw const DatabaseFailure(DatabaseIssue.notFound);
    if (p.revision != revision) {
      throw const DatabaseFailure(DatabaseIssue.conflict);
    }
    if (reopening ? p.progress != ProjectProgress.completed : !p.canEdit) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    return p;
  }

  void _replace(
    ProjectRecord p, {
    ProjectDraft? draft,
    ProjectStructure? content,
    bool completed = false,
  }) {
    final now = DateTime.now().toUtc();
    final updated = _record(
      p.key.id,
      draft ??
          ProjectDraft(
            title: p.title,
            description: p.description,
            structure: content ?? p.structure,
          ),
      p.revision + 1,
      p.metadata.createdAt!,
      now.isBefore(p.metadata.updatedAt!) ? p.metadata.updatedAt! : now,
      completed,
    );
    _commit({..._projects, p.key.id: updated});
  }

  @override
  Future<void> updateProject(
    String projectId,
    ProjectDraft draft, {
    required int expectedRevision,
  }) async {
    _replace(_current(projectId, expectedRevision), draft: draft);
  }

  @override
  Future<void> setStepChecked(
    ProjectRecord project,
    String stepId,
    bool checked,
  ) async {
    final p = _current(project.key.id, project.revision);
    _replace(p, content: p.structure!.withStepCheck(stepId, checked));
  }

  @override
  Future<void> completeProject(ProjectRecord project) async {
    final p = _current(project.key.id, project.revision);
    if (p.totalSteps == 0) {
      throw const DatabaseFailure(DatabaseIssue.emptyChecklist);
    }
    if (p.completedSteps != p.totalSteps) {
      throw const DatabaseFailure(DatabaseIssue.incompleteChecklist);
    }
    _replace(p, completed: true);
  }

  @override
  Future<void> reopenProject(ProjectRecord project) async {
    _replace(_current(project.key.id, project.revision, reopening: true));
  }

  @override
  Future<void> deleteProject(
    String projectId, {
    required int expectedRevision,
  }) async {
    final p = _current(projectId, expectedRevision);
    if (!p.isStandaloneDraft) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    _commit({..._projects}..remove(projectId));
  }
}

final class _Offset implements DatabaseCursor {
  const _Offset(this.start);
  final int start;
}
