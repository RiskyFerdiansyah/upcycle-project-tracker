import 'database_types.dart';

/// Common fields of a persisted record. The SDK adapter maps Firestore
/// timestamps to UTC DateTime before a record codec receives them.
final class RecordMetadata {
  const RecordMetadata._(this.createdAt, this.updatedAt);

  factory RecordMetadata.fromMap(
    Map<String, Object?> data, {
    bool hasPendingWrites = false,
  }) {
    if (data['schemaVersion'] != DatabaseSchema.version ||
        data['schemaVersion'] is! int) {
      malformedDatabaseRecord();
    }
    DateTime? timestamp(String field) {
      final value = data[field];
      if (value is DateTime) return value.toUtc();
      if (hasPendingWrites && value == null && data.containsKey(field)) {
        return null;
      }
      return malformedDatabaseRecord();
    }

    final created = timestamp('createdAt');
    final updated = timestamp('updatedAt');
    if (created != null && updated != null && updated.isBefore(created)) {
      malformedDatabaseRecord();
    }
    return RecordMetadata._(created, updated);
  }

  final DateTime? createdAt;
  final DateTime? updatedAt;

  Map<String, Object?> toMap() => {
    'schemaVersion': DatabaseSchema.version,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };
}

String databaseString(
  Map<String, Object?> data,
  String field, {
  bool allowBlank = false,
}) {
  final value = data[field];
  if (value is! String || (!allowBlank && value.trim().isEmpty)) {
    malformedDatabaseRecord();
  }
  return value;
}

T databaseEnum<T>(
  Map<String, Object?> data,
  String field,
  Map<String, T> values,
) {
  return values[data[field]] ?? malformedDatabaseRecord();
}

Never malformedDatabaseRecord() =>
    throw const DatabaseFailure(DatabaseIssue.malformedRecord);
