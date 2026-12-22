import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;

import '../errors/app_failure.dart';

enum DatabaseIssue {
  invalidArgument,
  malformedRecord,
  notFound,
  alreadyExists,
  conflict,
  permissionDenied,
  unauthenticated,
  unavailable,
  failedPrecondition,
  emptyChecklist,
  incompleteChecklist,
  accountChanged,
  unexpected,
}

final class DatabaseFailure extends AppFailure {
  const DatabaseFailure(this.issue, {this.reason});
  final String? reason;

  final DatabaseIssue issue;
}

enum DatabaseCollection {
  users('users'),
  publications('publications'),
  bookmarks('bookmarks'),
  collections('collections'),
  items('items'),
  projects('projects'),
  progressLogs('progress_logs', projectChild: true),
  projectCover('project_cover', projectChild: true),
  mediaTickets('media_tickets', projectChild: true);

  const DatabaseCollection(this.wireName, {this.projectChild = false});

  final String wireName;
  final bool projectChild;
  bool get library => this == bookmarks || this == collections || this == items;
  bool get versioned => this == projects || projectChild;
}

abstract final class DatabaseSchema {
  static const version = 1;
  static const firstProjectRevision = 1;
}

final class DocumentKey {
  DocumentKey(DatabaseCollection collection, String id)
    : this._(collection, id, null);

  DocumentKey.library(
    DatabaseCollection collection,
    String id,
    LibraryPath path,
  ) : this._(collection, id, null, path);

  DocumentKey._(this.collection, this.id, this.projectId, [this.libraryPath]) {
    if (collection.library != (libraryPath != null) ||
        (libraryPath != null && !libraryPath!.supports(collection)) ||
        collection.projectChild != (projectId != null) ||
        id.trim().isEmpty ||
        id.contains('/') ||
        id == '.' ||
        id == '..' ||
        (id.startsWith('__') && id.endsWith('__')) ||
        utf8.encode(id).length > 1500) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
  }

  /// New client drafts use a UID namespace so the create transaction can
  /// read a missing ID without exposing another owner's document existence.
  factory DocumentKey.standaloneProject(DocumentKey owner, String suffix) {
    if (owner.collection != DatabaseCollection.users ||
        owner.id.contains('~') ||
        _projectSuffix.stringMatch(suffix) != suffix) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    return DocumentKey(DatabaseCollection.projects, '${owner.id}~$suffix');
  }

  factory DocumentKey.projectChild(
    DocumentKey project,
    DatabaseCollection collection,
    String id,
  ) {
    if (project.collection != DatabaseCollection.projects ||
        !collection.projectChild) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    return DocumentKey._(collection, id, project.id);
  }

  static final _projectSuffix = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  final DatabaseCollection collection;
  final String id;
  final String? projectId;

  final LibraryPath? libraryPath;
  String get collectionPath => libraryPath != null
      ? '${libraryPath!.parent}/${collection.wireName}'
      : projectId == null
      ? collection.wireName
      : 'projects/$projectId/${collection.wireName}';
  String get path => '$collectionPath/$id';

  @override
  bool operator ==(Object other) =>
      other is DocumentKey &&
      other.collection == collection &&
      other.id == id &&
      other.projectId == projectId &&
      other.libraryPath == libraryPath;

  @override
  int get hashCode => Object.hash(collection, id, projectId, libraryPath);
}

/// Only accepts typed user and collection parents, never a caller-supplied path.
final class LibraryPath {
  LibraryPath(String uid, {this.collectionId})
    : owner = DocumentKey(DatabaseCollection.users, uid) {
    if (collectionId != null &&
        !RegExp(r'^[A-Za-z0-9_-]{24}$').hasMatch(collectionId!)) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
  }
  final DocumentKey owner;
  final String? collectionId;
  String get parent => collectionId == null
      ? owner.path
      : '${owner.path}/collections/$collectionId';
  bool supports(DatabaseCollection kind) => collectionId == null
      ? kind == DatabaseCollection.collections ||
            kind == DatabaseCollection.bookmarks
      : kind == DatabaseCollection.items;
  @override
  bool operator ==(Object other) =>
      other is LibraryPath &&
      other.owner == owner &&
      other.collectionId == collectionId;
  @override
  int get hashCode => Object.hash(owner, collectionId);
}

enum DatabaseReadSource { server, cache, serverAndCache }

final class DatabaseMetadata {
  const DatabaseMetadata({
    required this.isFromCache,
    required this.hasPendingWrites,
  });

  final bool isFromCache;
  final bool hasPendingWrites;

  bool get isServerConfirmed => !isFromCache && !hasPendingWrites;
}

/// A missing value is authoritative only when its metadata is server-confirmed.
final class DatabaseRead<T> {
  const DatabaseRead({required this.value, required this.metadata});

  final T? value;
  final DatabaseMetadata metadata;

  DatabaseRead<R> map<R>(R Function(T value) convert) {
    final record = value;
    return DatabaseRead(
      value: record == null ? null : convert(record),
      metadata: metadata,
    );
  }
}

final class DatabaseDocument {
  DatabaseDocument(this.key, Map<String, Object?> fields, this.metadata)
    : fields = Map.unmodifiable(fields);

  final DocumentKey key;
  final Map<String, Object?> fields;
  final DatabaseMetadata metadata;
}

enum DatabaseField {
  status,
  publishedAt,
  creatorId,
  categoryId,
  difficulty,
  titleKey,
  createdAt,
  updatedAt,
  ownerUid,
  title,
  progressStatus,
  revision,
  mediaState,
}

enum DatabaseComparison {
  equal,
  lessThan,
  lessThanOrEqual,
  greaterThan,
  greaterThanOrEqual,
}

typedef DatabaseFilter = ({
  DatabaseField field,
  DatabaseComparison comparison,
  Object value,
});

typedef DatabaseOrder = ({DatabaseField field, bool descending});

/// A bounded query over the initial collections and known indexed field names.
final class DatabaseQuery {
  DatabaseQuery(
    this.collection, {
    this.project,
    this.libraryPath,
    List<DatabaseFilter> filters = const [],
    List<DatabaseOrder> orderBy = const [],
    this.limit = 20,
  }) : filters = List.unmodifiable(filters),
       orderBy = List.unmodifiable(orderBy) {
    if (limit < 1 ||
        limit > 100 ||
        collection.library != (libraryPath != null) ||
        (libraryPath != null &&
            (!libraryPath!.supports(collection) ||
                limit >
                    (collection == DatabaseCollection.collections
                        ? 30
                        : 12))) ||
        (collection == DatabaseCollection.publications &&
            (limit > 24 ||
                !filters.any(
                  (f) =>
                      f.field == DatabaseField.status &&
                      f.comparison == DatabaseComparison.equal,
                ))) ||
        collection.projectChild != (project != null) ||
        (project != null &&
            project!.collection != DatabaseCollection.projects)) {
      _invalid();
    }

    final orderFields = <DatabaseField>{};
    for (final order in this.orderBy) {
      if (!_supports(order.field) || !orderFields.add(order.field)) _invalid();
    }

    DatabaseField? rangeField;
    for (final filter in this.filters) {
      if (!_supports(filter.field) ||
          !_validValue(filter.field, filter.value)) {
        _invalid();
      }
      if (filter.comparison != DatabaseComparison.equal) {
        if (rangeField != null && rangeField != filter.field) _invalid();
        rangeField = filter.field;
      }
    }
    if (rangeField != null &&
        (this.orderBy.isEmpty || this.orderBy.first.field != rangeField)) {
      _invalid();
    }
  }

  final DatabaseCollection collection;
  final DocumentKey? project;
  final LibraryPath? libraryPath;
  final List<DatabaseFilter> filters;
  final List<DatabaseOrder> orderBy;
  final int limit;

  String get collectionPath => libraryPath != null
      ? '${libraryPath!.parent}/${collection.wireName}'
      : project == null
      ? collection.wireName
      : '${project!.path}/${collection.wireName}';

  DocumentKey keyFor(String id) => libraryPath != null
      ? DocumentKey.library(collection, id, libraryPath!)
      : project == null
      ? DocumentKey(collection, id)
      : DocumentKey.projectChild(project!, collection, id);

  bool sameShape(DatabaseQuery other) =>
      collection == other.collection &&
      project == other.project &&
      libraryPath == other.libraryPath &&
      listEquals(filters, other.filters) &&
      listEquals(orderBy, other.orderBy);

  bool _supports(DatabaseField field) => switch (field) {
    DatabaseField.creatorId ||
    DatabaseField.categoryId ||
    DatabaseField.difficulty ||
    DatabaseField.titleKey ||
    DatabaseField.publishedAt ||
    DatabaseField.status => collection == DatabaseCollection.publications,
    DatabaseField.createdAt ||
    DatabaseField.updatedAt => collection != DatabaseCollection.publications,
    DatabaseField.mediaState => collection == DatabaseCollection.mediaTickets,
    _ => collection == DatabaseCollection.projects,
  };

  bool _validValue(DatabaseField field, Object value) => switch (field) {
    DatabaseField.creatorId =>
      value is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(value),
    DatabaseField.categoryId ||
    DatabaseField.difficulty ||
    DatabaseField.titleKey =>
      value is String && value.isNotEmpty && utf8.encode(value).length <= 1500,
    DatabaseField.status => value == 'published',
    DatabaseField.publishedAt ||
    DatabaseField.createdAt ||
    DatabaseField.updatedAt => value is DateTime,
    DatabaseField.revision =>
      value is int && value >= DatabaseSchema.firstProjectRevision,
    DatabaseField.ownerUid => value is String && value.trim().isNotEmpty,
    DatabaseField.title ||
    DatabaseField.progressStatus ||
    DatabaseField.mediaState => value is String,
  };

  Never _invalid() =>
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
}

/// An opaque continuation returned by the matching database helper.
abstract interface class DatabaseCursor {}

final class DatabasePage<T> {
  DatabasePage({
    required List<T> records,
    required this.metadata,
    this.nextCursor,
  }) : records = List.unmodifiable(records);

  final List<T> records;
  final DatabaseMetadata metadata;
  final DatabaseCursor? nextCursor;

  DatabasePage<R> map<R>(R Function(T record) convert) => DatabasePage(
    records: records.map(convert).toList(),
    metadata: metadata,
    nextCursor: nextCursor,
  );
}
