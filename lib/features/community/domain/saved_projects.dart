import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';
import 'publication.dart';

final _publicationId = RegExp(r'^[a-zA-Z0-9]{20}$');
final _privateId = RegExp(r'^[a-zA-Z0-9_-]{24}$');

int _revision(DatabaseDocument doc) {
  final n = doc.fields['revision'];
  if (n is! int || n < 1) malformedDatabaseRecord();
  return n;
}

String savedId(DatabaseDocument doc) {
  RecordMetadata.fromMap(doc.fields);
  final id = databaseString(doc.fields, 'publicationId');
  if (doc.key.id != id || !_publicationId.hasMatch(id)) {
    malformedDatabaseRecord();
  }
  return id;
}

final class Bookmark {
  Bookmark.fromDocument(DatabaseDocument doc)
    : publicationId = savedId(doc),
      revision = _revision(doc),
      saveId = databaseString(doc.fields, 'saveId') {
    final ids = doc.fields['collectionIds'];
    if (doc.key.collection != DatabaseCollection.bookmarks ||
        !_privateId.hasMatch(saveId) ||
        ids is! List ||
        ids.length > 30 ||
        ids.any((id) => id is! String || !_privateId.hasMatch(id)) ||
        ids.toSet().length != ids.length) {
      malformedDatabaseRecord();
    }
    collectionIds = Set.unmodifiable(ids.cast<String>());
  }
  final String publicationId, saveId;
  final int revision;
  late final Set<String> collectionIds;
}

final class SavedCollection {
  SavedCollection.fromDocument(DatabaseDocument doc)
    : id = doc.key.id,
      name = databaseString(doc.fields, 'name'),
      revision = _revision(doc) {
    RecordMetadata.fromMap(doc.fields);
    final n = doc.fields['count'];
    if (doc.key.collection != DatabaseCollection.collections ||
        !_privateId.hasMatch(id) ||
        name.runes.length > 60 ||
        n is! int ||
        n < 0 ||
        n > 200) {
      malformedDatabaseRecord();
    }
    count = n;
  }
  final String id, name;
  final int revision;
  late final int count;
}

typedef SavedPageRequest = ({String? collectionId, DatabaseCursor? after});

abstract interface class SavedProjectsRepository {
  Future<Bookmark?> bookmark(String id);
  Future<Publication?> activeCard(String id);
  Future<List<SavedCollection>> collections();
  Future<DatabasePage<String>> page(SavedPageRequest request);
  Future<void> save(Publication project);
  Future<void> unsave(Bookmark bookmark);
  Future<void> create(String id, String name);
  Future<void> rename(SavedCollection group, String name);
  Future<void> delete(SavedCollection group);
  Future<void> membership(
    Bookmark bookmark,
    SavedCollection group, {
    int? addVersion,
  });
}
