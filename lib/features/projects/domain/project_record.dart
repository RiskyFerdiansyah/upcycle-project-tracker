import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';
import 'project_structure.dart';

enum ProjectOrigin { original, remake }

enum ProjectProgress {
  notStarted('not_started'),
  inProgress('in_progress'),
  completed('completed');

  const ProjectProgress(this.wireValue);
  final String wireValue;
}

final class RemakeSource {
  RemakeSource.fromMap(Map<String, Object?> data)
    : publicationId = databaseString(data, 'publicationId'),
      creatorId = databaseString(data, 'creatorId'),
      creatorName = databaseString(data, 'creatorName'),
      title = databaseString(data, 'title'),
      version = data['version'] is int
          ? data['version']! as int
          : malformedDatabaseRecord() {
    if (data.length != 5 ||
        version < 1 ||
        !RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(publicationId) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(creatorId) ||
        creatorName.runes.length > 80 ||
        title.runes.length > 160) {
      malformedDatabaseRecord();
    }
  }

  final String publicationId, creatorId, creatorName, title;
  final int version;

  Map<String, Object?> toMap() => {
    'publicationId': publicationId,
    'creatorId': creatorId,
    'creatorName': creatorName,
    'title': title,
    'version': version,
  };
}

/// Private projects include both originals and attributed remakes.
final class ProjectRecord {
  const ProjectRecord._({
    required this.key,
    required this.owner,
    required this.title,
    required this.description,
    required this.origin,
    required this.source,
    required this.progress,
    required this.completedSteps,
    required this.totalSteps,
    required this.revision,
    required this.metadata,
    required this.isStandalone,
    required this.structure,
    required this.hasVersionedStructure,
    required this.structureHasChecks,
    required this.structureCount,
    required this.documentationEnabled,
  });

  factory ProjectRecord.fromDocument(
    DatabaseDocument document, {
    ProjectStructure? versionedStructure,
  }) => ProjectRecord.fromMap(
    document.key,
    document.fields,
    hasPendingWrites: document.metadata.hasPendingWrites,
    versionedStructure: versionedStructure,
  );

  factory ProjectRecord.fromMap(
    DocumentKey key,
    Map<String, Object?> fields, {
    bool hasPendingWrites = false,
    ProjectStructure? versionedStructure,
  }) {
    if (key.collection != DatabaseCollection.projects) {
      malformedDatabaseRecord();
    }
    final ownerUid = databaseString(fields, 'ownerUid');
    final DocumentKey owner;
    try {
      owner = DocumentKey(DatabaseCollection.users, ownerUid);
    } on DatabaseFailure {
      malformedDatabaseRecord();
    }

    final revision = fields['revision'];
    final completed = fields['completedSteps'];
    final total = fields['totalSteps'];
    if (revision is! int ||
        revision < DatabaseSchema.firstProjectRevision ||
        completed is! int ||
        total is! int ||
        completed < 0 ||
        completed > total) {
      malformedDatabaseRecord();
    }

    final title = databaseString(fields, 'title', allowBlank: true);
    final description = databaseString(fields, 'description', allowBlank: true);
    final versioned = fields['structureVersion'] == 2;
    final count = fields['structureCount'];
    if (fields.containsKey('structureCount') &&
        (!versioned ||
            count is! int ||
            count < 0 ||
            count > ProjectStructure.maxVersionedEntries)) {
      malformedDatabaseRecord();
    }
    if ((fields.containsKey('structureVersion') && !versioned) ||
        (versioned &&
            (fields['structureHasChecks'] is! bool ||
                fields.containsKey('tutorial') ||
                fields.containsKey('materials') ||
                fields.containsKey('tools')))) {
      malformedDatabaseRecord();
    }
    final structure = versioned
        ? versionedStructure
        : fields.containsKey('tutorial')
        ? ProjectStructure.fromMap(fields)
        : null;
    final hasChecks = versioned
        ? fields['structureHasChecks'] as bool
        : (structure?.hasChecks ?? false);
    final progress = databaseEnum(fields, 'progressStatus', {
      for (final value in ProjectProgress.values) value.wireValue: value,
    });
    if (structure != null &&
        ((count != null && count != structure.entryCount) ||
            total != structure.requiredCount ||
            completed != structure.checkedRequiredCount ||
            hasChecks != structure.hasChecks ||
            (progress == ProjectProgress.completed
                ? total == 0 || completed != total
                : progress != activeProjectProgress(structure)))) {
      malformedDatabaseRecord();
    }
    if (versioned &&
        ((completed > 0 && !hasChecks) ||
            (progress == ProjectProgress.completed
                ? total == 0 || completed != total
                : (progress == ProjectProgress.notStarted) !=
                      (completed == 0)))) {
      malformedDatabaseRecord();
    }
    // The codec has already validated the 11 base fields. Additional fields
    // outside the three structure fields indicate managed or future data.
    final documentationEnabled = fields['documentationEnabled'] == true;
    final sourceFields = fields['source'];
    final source =
        fields['origin'] == 'remake' &&
            versioned &&
            documentationEnabled &&
            fields.length == 16 &&
            count != null &&
            sourceFields is Map<String, Object?>
        ? RemakeSource.fromMap(sourceFields)
        : null;
    final standalone =
        fields.length ==
            (versioned
                    ? (fields.containsKey('structureCount') ? 14 : 13)
                    : structure == null
                    ? 11
                    : 14) +
                (documentationEnabled ? 1 : 0) &&
        fields['origin'] == ProjectOrigin.original.name &&
        (versioned ||
            structure != null ||
            (progress == ProjectProgress.notStarted &&
                completed == 0 &&
                total == 0)) &&
        title.runes.length <= 160 &&
        description.runes.length <= 10000;
    return ProjectRecord._(
      key: key,
      owner: owner,
      title: title,
      description: description,
      isStandalone: standalone,
      source: source,
      documentationEnabled: documentationEnabled,
      structure: structure,
      hasVersionedStructure: versioned,
      structureHasChecks: hasChecks,
      structureCount: count as int?,
      origin: databaseEnum(fields, 'origin', const {
        'original': ProjectOrigin.original,
        'remake': ProjectOrigin.remake,
      }),
      progress: progress,
      completedSteps: completed,
      totalSteps: total,
      revision: revision,
      metadata: RecordMetadata.fromMap(
        fields,
        hasPendingWrites: hasPendingWrites,
      ),
    );
  }

  final DocumentKey key;
  final DocumentKey owner;
  final String title;
  final String description;
  final ProjectOrigin origin;
  final RemakeSource? source;
  final ProjectProgress progress;
  final int completedSteps;
  final int totalSteps;
  final int revision;
  final RecordMetadata metadata;

  final ProjectStructure? structure;
  final bool hasVersionedStructure;
  final bool structureHasChecks;
  final int? structureCount;
  final bool documentationEnabled;

  /// Presentation hints. Firestore Rules enforce eligibility on each write.
  final bool isStandalone;
  bool get canManage => isStandalone || source != null;
  bool get canEdit => canManage && progress != ProjectProgress.completed;
  bool get isStandaloneDraft =>
      isStandalone &&
      !documentationEnabled &&
      progress == ProjectProgress.notStarted &&
      !structureHasChecks;
  double get fractionComplete =>
      totalSteps == 0 ? 0 : completedSteps / totalSteps;

  Map<String, Object?> toMap() => {
    ...metadata.toMap(),
    'ownerUid': owner.id,
    'title': title,
    'description': description,
    'origin': origin.name,
    'source': ?source?.toMap(),
    'progressStatus': progress.wireValue,
    'completedSteps': completedSteps,
    'totalSteps': totalSteps,
    'revision': revision,
    if (hasVersionedStructure) ...{
      'structureVersion': 2,
      'structureHasChecks': structureHasChecks,
      'structureCount': ?structureCount,
    } else
      ...?structure?.toMap(),
    if (documentationEnabled) 'documentationEnabled': true,
  };
}

ProjectProgress activeProjectProgress(ProjectStructure structure) =>
    structure.checkedRequiredCount == 0
    ? ProjectProgress.notStarted
    : ProjectProgress.inProgress;

Map<String, Object?> projectProgressFields(ProjectStructure structure) => {
  'progressStatus': activeProjectProgress(structure).wireValue,
  'completedSteps': structure.checkedRequiredCount,
  'totalSteps': structure.requiredCount,
};
