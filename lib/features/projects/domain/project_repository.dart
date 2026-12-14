import 'dart:convert';
import 'dart:math';

import '../../../core/database/database_types.dart';
import 'project_record.dart';
import 'project_structure.dart';

abstract interface class ProjectRepository {
  Future<String> createProject(ProjectDraft draft, {String? requestId});

  Future<DatabaseRead<ProjectRecord>> readProject(String projectId);

  Future<DatabasePage<ProjectRecord>> readMyProjects({
    int limit = 20,
    DatabaseCursor? after,
  });

  Future<void> updateProject(
    String projectId,
    ProjectDraft draft, {
    required int expectedRevision,
  });

  Future<void> setStepChecked(
    ProjectRecord project,
    String stepId,
    bool checked,
  );

  Future<void> completeProject(ProjectRecord project);

  Future<void> reopenProject(ProjectRecord project);

  Future<void> deleteProject(String projectId, {required int expectedRevision});
}

/// Keep the same request ID when retrying an uncertain create.
String newProjectRequestId() {
  final random = Random.secure();
  return base64Url.encode(List.generate(18, (_) => random.nextInt(256)));
}

/// Ownership, progress and metadata are supplied by the persistence workflow.
final class ProjectDraft {
  const ProjectDraft({
    required this.title,
    required this.description,
    this.structure,
  });

  final String title;
  final String description;
  final ProjectStructure? structure;

  static final _blank = RegExp(
    r'^[\s\p{Z}\u000B\u0085\uFEFF]*$',
    unicode: true,
  );

  static String? validateTitle(String? input) {
    final value = input?.trim() ?? '';
    if (_blank.hasMatch(value)) return 'Enter a project title.';
    return value.runes.length > 160 ? 'Use at most 160 characters.' : null;
  }

  static String? validateDescription(String? input) =>
      (input?.trim().runes.length ?? 0) > 10000
      ? 'Use at most 10,000 characters.'
      : null;

  Map<String, Object?> toMap() => {'title': title, 'description': description};

  Map<String, Object?> toValidatedMap() {
    final content = structure;
    if (validateTitle(title) != null ||
        validateDescription(description) != null ||
        (content != null &&
            (!content.isValid || !content.fitsLegacyEnvelope))) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    return {
      ...ProjectDraft(
        title: title.trim(),
        description: description.trim(),
      ).toMap(),
      if (content != null) ...content.toMap(),
      if (content != null) ...projectProgressFields(content),
    };
  }

  Map<String, Object?> toVersionedDraft() {
    final content = structure;
    if (validateTitle(title) != null ||
        validateDescription(description) != null ||
        (content != null && !content.isValid)) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    return {
      'title': title.trim(),
      'description': description.trim(),
      if (content != null) 'content': content.toVersionedDraft(),
    };
  }
}
