import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/trusted_callable.dart';
import '../domain/publication.dart';
import '../domain/publication_inputs.dart';
import 'firestore_saved_projects.dart';
import 'firestore_social.dart';

final class FirestorePublications
    implements
        PublicationRepository,
        PublicationInputRepository,
        RemakeRepository {
  FirestorePublications(this._database, this._scope, this._call);

  final DatabaseHelper _database;
  final DatabaseAccountScope _scope;
  final TrustedCallable _call;
  FirestoreSocial get social => FirestoreSocial(_database, _scope, _call);

  FirestoreSavedProjects get savedProjects =>
      FirestoreSavedProjects(_database, _scope, _call);

  // Forward cancellation to Firestore even when no new event arrives.
  // An async* loop awaiting the next snapshot can outlive the route.
  Stream<int?> activeVersion(String id) => authorizedVersions(
    (_database as PublicationMonitor).activeVersion(id),
    _scope,
  );

  @override
  Future<String> recreate(Publication publication) => _scope.run(() async {
    final result = await _call.run(
      uid: _scope.uid,
      operation: 'recreate',
      fields: {'publicationId': publication.id, 'version': publication.version},
    );
    final id = databaseString(result, 'projectId');
    if (!id.startsWith('${_scope.uid}~remake-')) malformedDatabaseRecord();
    return id;
  });

  Publication _decode(DatabaseDocument document) {
    if (!document.metadata.isServerConfirmed ||
        document.fields['publishedAt'] is! DateTime ||
        document.key.collection != DatabaseCollection.publications) {
      malformedDatabaseRecord();
    }
    return Publication.fromMap(document.key.id, document.fields);
  }

  @override
  Future<DatabasePage<Publication>> page({
    DiscoveryQuery query = recentProjects,
    DatabaseCursor? after,
  }) => _scope.run(() async {
    final page = await _database.query(publicationQuery(query), after: after);
    if (!page.metadata.isServerConfirmed) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    return page.map(_decode);
  });

  @override
  Future<PublishedTutorial?> detail(String id) => _scope.run(() async {
    try {
      final response = await _database.read(
        DocumentKey(DatabaseCollection.publications, id),
      );
      if (!response.metadata.isServerConfirmed) {
        throw const DatabaseFailure(DatabaseIssue.unavailable);
      }
      if (response.value == null) return null;
      final project = _decode(response.value!);
      final fields = await _call.run(
        uid: _scope.uid,
        operation: 'detail',
        fields: {'publicationId': id, 'version': project.version},
      );
      return PublishedTutorial.fromMap(project, fields);
    } on DatabaseFailure catch (e) {
      if (e.issue == DatabaseIssue.permissionDenied ||
          e.issue == DatabaseIssue.notFound) {
        return null;
      }
      rethrow;
    }
  });

  @override
  Future<Uint8List> photo(PhotoKey photo) => _scope.run(() async {
    final data = await _call.run(
      uid: _scope.uid,
      operation: 'image',
      fields: {
        'publicationId': photo.publicationId,
        'version': photo.version,
        'slot': photo.slot.name,
      },
    );
    return base64Decode(databaseString(data, 'jpeg'));
  });

  Future<Map<String, Object?>> _author(
    PublicationSource source,
    String operation, [
    Map<String, Object?> fields = const {},
  ]) => _scope.run(
    () => _call.run(
      uid: _scope.uid,
      projectId: source.projectId,
      revision: source.revision,
      operation: operation,
      fields: fields,
    ),
  );

  PublicationInputs _inputs(Map<String, Object?> data) {
    final pending = data['pending'] as Map<String, Object?>?;
    return (
      revision: data['selectionRevision'] as int,
      cover: data['cover'] == null
          ? null
          : base64Decode(databaseString(data, 'cover')),
      result: data['result'] == null
          ? null
          : base64Decode(databaseString(data, 'result')),
      fresh: data['fresh'] != false,
      pending: pending == null
          ? null
          : (
              id: databaseString(pending, 'ticket'),
              slot: PhotoSlot.values.byName(databaseString(pending, 'slot')),
              thumbnail: base64Decode(databaseString(pending, 'thumbnail')),
            ),
    );
  }

  @override
  Future<PublicationInputs> photos(PublicationSource source) async =>
      _inputs(await _author(source, 'photos'));

  @override
  Future<PublicationInputs> changePhoto(
    PublicationSource source,
    int selectionRevision,
    PhotoSlot slot,
    PhotoAction action, {
    String? ticket,
    Uint8List? jpeg,
  }) async => _inputs(
    await _author(source, action.name, {
      'slot': slot.name,
      'selectionRevision': selectionRevision,
      'ticket': ?ticket,
      if (jpeg != null) ...{
        'contentType': 'image/jpeg',
        'bytes': base64Encode(jpeg),
      },
    }),
  );

  PublicationStatus _status(Map<String, Object?> data) => (
    status: databaseString(data, 'status'),
    revision: data['publicationRevision'] as int,
    version: data['version'] as int,
  );

  @override
  Future<PublicationStatus> status(PublicationSource source) async =>
      _status(await _author(source, 'status'));

  Map<String, Object?> _selection(PublicationSelection value) => {
    'categoryId': value.category,
    'difficulty': value.difficulty,
    'cover': true,
    'result': true,
  };

  @override
  Future<PublicationPreview> preview(
    PublicationSource source,
    PublicationSelection selection,
  ) async {
    final data = await _author(source, 'preview', _selection(selection));
    final project = Publication.fromMap(
      '',
      data['card'] as Map<String, Object?>,
    );
    return (
      tutorial: PublishedTutorial.fromMap(project, data),
      selection: selection,
      cover: base64Decode(databaseString(data, 'cover')),
      result: base64Decode(databaseString(data, 'result')),
      revision: data['publicationRevision'] as int,
      digest: databaseString(data, 'preview'),
    );
  }

  @override
  Future<PublicationStatus> publish(
    PublicationSource source,
    PublicationPreview preview,
    String requestId,
  ) async => _status(
    await _author(source, 'publish', {
      ..._selection(preview.selection),
      'publicationRevision': preview.revision,
      'preview': preview.digest,
      'consent': preview.digest,
      'requestId': requestId,
    }),
  );

  @override
  Future<PublicationStatus> archive(
    PublicationSource source,
    int revision,
    String requestId,
  ) async => _status(
    await _author(source, 'archive', {
      'publicationRevision': revision,
      'requestId': requestId,
    }),
  );
}

Stream<int?> authorizedVersions(
  Stream<int?> versions,
  DatabaseAccountScope scope,
) => Stream.multi((output) {
  final subscription = versions
      .asyncMap((version) => scope.run(() async => version))
      .listen(
        output.add,
        cancelOnError: true,
        onDone: output.close,
        onError: (Object error, StackTrace stack) {
          // Auth revocation or a lost watch must hide already rendered data.
          // cancelOnError detaches from the SDK before forwarding the denial.
          output.add(null);
          output.close();
        },
      );
  output.onCancel = subscription.cancel;
});

DatabaseQuery publicationQuery(DiscoveryQuery query) {
  final prefix = query.prefix.trim().toLowerCase();
  if ((query.category != null && !categories.contains(query.category)) ||
      (query.difficulty != null && !difficulties.contains(query.difficulty)) ||
      query.prefix.runes.length > 80) {
    throw const DatabaseFailure(DatabaseIssue.invalidArgument);
  }
  final alphabetical = prefix.isNotEmpty || query.alphabetical;
  return DatabaseQuery(
    DatabaseCollection.publications,
    filters: [
      (
        field: DatabaseField.status,
        comparison: DatabaseComparison.equal,
        value: 'published',
      ),
      if (query.category case final category?)
        (
          field: DatabaseField.categoryId,
          comparison: DatabaseComparison.equal,
          value: category,
        ),
      if (query.difficulty case final difficulty?)
        (
          field: DatabaseField.difficulty,
          comparison: DatabaseComparison.equal,
          value: difficulty,
        ),
      if (prefix.isNotEmpty) ...[
        (
          field: DatabaseField.titleKey,
          comparison: DatabaseComparison.greaterThanOrEqual,
          value: prefix,
        ),
        if (_successor(prefix) case final end?)
          (
            field: DatabaseField.titleKey,
            comparison: DatabaseComparison.lessThan,
            value: end,
          ),
      ],
    ],
    orderBy: [
      (
        field: alphabetical
            ? DatabaseField.titleKey
            : DatabaseField.publishedAt,
        descending: !alphabetical,
      ),
    ],
    limit: 12,
  );
}

// First Unicode scalar string after every title with this prefix.
// A fixed sentinel like U+F8FF would skip titles containing emoji.
String? _successor(String prefix) {
  final points = prefix.runes.toList();
  while (points.isNotEmpty) {
    final last = points.removeLast();
    if (last < 0x10ffff) {
      return String.fromCharCodes([
        ...points,
        last == 0xd7ff ? 0xe000 : last + 1,
      ]);
    }
  }
  return null;
}
