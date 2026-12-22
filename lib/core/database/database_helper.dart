import 'database_types.dart';

abstract interface class EducationMonitor {
  Stream<Map<String, Object?>?> educationAccess(String uid);
}

abstract interface class InteractionMonitor {
  Stream<int?> interactionSequence(String id, int version);
}

abstract interface class PublicationMonitor {
  Stream<int?> activeVersion(String id);
}

abstract interface class DatabaseHelper {
  Future<void> create(DocumentKey key, Map<String, Object?> fields);

  Future<DatabaseRead<DatabaseDocument>> read(
    DocumentKey key, {
    DatabaseReadSource source = DatabaseReadSource.server,
  });

  Future<DatabasePage<DatabaseDocument>> query(
    DatabaseQuery query, {
    DatabaseReadSource source = DatabaseReadSource.server,
    DatabaseCursor? after,
  });

  Future<void> update(
    DocumentKey key,
    Map<String, Object?> fields, {
    int? expectedRevision,
  });

  Future<void> delete(DocumentKey key, {int? expectedRevision});
}
