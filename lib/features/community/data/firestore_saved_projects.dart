import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/trusted_callable.dart';
import '../../projects/domain/project_repository.dart';
import '../domain/publication.dart';
import '../domain/saved_projects.dart';

final class FirestoreSavedProjects implements SavedProjectsRepository {
  FirestoreSavedProjects(this._database, this._scope, this._call);
  final DatabaseHelper _database;
  final DatabaseAccountScope _scope;
  final TrustedCallable _call;
  static const _order = [(field: DatabaseField.createdAt, descending: true)];

  void _confirmed(DatabaseMetadata metadata) {
    if (!metadata.isServerConfirmed) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
  }

  DatabaseDocument _owned(DatabaseDocument doc, LibraryPath expected) {
    _confirmed(doc.metadata);
    if (doc.key.libraryPath != expected) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    return doc;
  }

  @override
  Future<Bookmark?> bookmark(String id) => _scope.run(() async {
    final path = LibraryPath(_scope.uid);
    final key = DocumentKey.library(DatabaseCollection.bookmarks, id, path);
    final read = await _database.read(key);
    _confirmed(read.metadata);
    if (read.value == null) return null;
    if (read.value!.key != key) malformedDatabaseRecord();
    return Bookmark.fromDocument(_owned(read.value!, path));
  });

  @override
  Future<Publication?> activeCard(String id) => _scope.run(() async {
    try {
      final key = DocumentKey(DatabaseCollection.publications, id);
      final read = await _database.read(key);
      _confirmed(read.metadata);
      final doc = read.value;
      if (doc == null) return null;
      if (doc.key != key || doc.fields['publishedAt'] is! DateTime) {
        malformedDatabaseRecord();
      }
      return Publication.fromMap(id, doc.fields);
    } on DatabaseFailure catch (e) {
      if (e.issue == DatabaseIssue.permissionDenied ||
          e.issue == DatabaseIssue.notFound) {
        return null;
      }
      rethrow;
    }
  });

  @override
  Future<List<SavedCollection>> collections() => _scope.run(() async {
    final path = LibraryPath(_scope.uid);
    final result = await _database.query(
      DatabaseQuery(
        DatabaseCollection.collections,
        libraryPath: path,
        limit: 30,
        orderBy: _order,
      ),
    );
    _confirmed(result.metadata);
    return result.records
        .map((doc) => SavedCollection.fromDocument(_owned(doc, path)))
        .toList(growable: false);
  });

  @override
  Future<DatabasePage<String>> page(
    SavedPageRequest request,
  ) => _scope.run(() async {
    final path = LibraryPath(_scope.uid, collectionId: request.collectionId);
    final collection = request.collectionId == null
        ? DatabaseCollection.bookmarks
        : DatabaseCollection.items;
    final result = await _database.query(
      DatabaseQuery(collection, libraryPath: path, limit: 12, orderBy: _order),
      after: request.after,
    );
    _confirmed(result.metadata);
    return result.map((doc) {
      if (doc.key.collection != collection) malformedDatabaseRecord();
      return savedId(_owned(doc, path));
    });
  });

  Future<void> _mutate(String operation, Map<String, Object?> fields) =>
      _scope.run(() async {
        await _call.run(uid: _scope.uid, operation: operation, fields: fields);
      });
  Map<String, Object?> _key(Bookmark saved) => {
    'publicationId': saved.publicationId,
    'saveId': saved.saveId,
    'revision': saved.revision,
  };

  @override
  Future<void> save(Publication project) => _mutate('save', {
    'publicationId': project.id,
    'version': project.version,
    'saveId': newProjectRequestId(),
  });
  @override
  Future<void> unsave(Bookmark bookmark) => _mutate('unsave', _key(bookmark));
  @override
  Future<void> create(String id, String name) =>
      _mutate('createCollection', {'collectionId': id, 'name': name});
  @override
  Future<void> rename(SavedCollection group, String name) => _mutate(
    'renameCollection',
    {'collectionId': group.id, 'revision': group.revision, 'name': name},
  );
  @override
  Future<void> delete(SavedCollection group) => _mutate('deleteCollection', {
    'collectionId': group.id,
    'revision': group.revision,
  });
  @override
  Future<void> membership(
    Bookmark bookmark,
    SavedCollection group, {
    int? addVersion,
  }) => _mutate(addVersion == null ? 'removeItem' : 'addItem', {
    ..._key(bookmark),
    'collectionId': group.id,
    'version': ?addVersion,
  });
}
