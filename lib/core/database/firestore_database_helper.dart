import 'package:cloud_firestore/cloud_firestore.dart';

import 'database_helper.dart';
import 'database_types.dart';

/// Uses the Firebase client supplied by the application bootstrap.
final class FirestoreDatabaseHelper
    implements
        DatabaseHelper,
        PublicationMonitor,
        InteractionMonitor,
        EducationMonitor {
  FirestoreDatabaseHelper(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Stream<Map<String, Object?>?> educationAccess(String uid) => _firestore
      .collection('education_access')
      .doc(DocumentKey(DatabaseCollection.users, uid).id)
      .snapshots(includeMetadataChanges: true)
      .map(
        (doc) => doc.metadata.isFromCache || doc.metadata.hasPendingWrites
            ? null
            : doc.data(),
      );

  @override
  Stream<int?> activeVersion(String id) => _firestore
      .collection(
        DocumentKey(DatabaseCollection.publications, id).collectionPath,
      )
      .where(FieldPath.documentId, isEqualTo: id)
      .where('status', isEqualTo: 'published')
      .limit(1)
      .snapshots(includeMetadataChanges: true)
      .map((page) {
        if (page.metadata.isFromCache || page.metadata.hasPendingWrites) {
          return null;
        }
        return page.docs.isEmpty
            ? 0
            : page.docs.single.data()['version'] as int;
      })
      .distinct();

  @override
  Stream<int?> interactionSequence(String id, int version) =>
      _reference(DocumentKey(DatabaseCollection.publications, id))
          .collection('activity')
          .doc(version.toString())
          .snapshots(includeMetadataChanges: true)
          .map((value) {
            if (value.metadata.isFromCache || value.metadata.hasPendingWrites) {
              return null;
            }
            return value.data()?['sequence'] as int? ?? 0;
          })
          .distinct();

  static final _fieldName = RegExp(r'^[A-Za-z][A-Za-z0-9_]*$');
  static const _managedFields = {
    'createdAt',
    'updatedAt',
    'schemaVersion',
    'revision',
  };

  DocumentReference<Map<String, dynamic>> _reference(DocumentKey key) =>
      _firestore.collection(key.collectionPath).doc(key.id);

  @override
  Future<void> create(DocumentKey key, Map<String, Object?> fields) =>
      _operation(() async {
        _validateFields(fields);
        final isProject = key.collection == DatabaseCollection.projects;
        final owner = fields['ownerUid'];
        if (isProject && owner is String) {
          DocumentKey(DatabaseCollection.users, owner);
        } else if (isProject || fields.containsKey('ownerUid')) {
          throw const DatabaseFailure(DatabaseIssue.invalidArgument);
        }
        final data = <String, Object?>{
          ...fields,
          'schemaVersion': DatabaseSchema.version,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          if (key.collection.versioned)
            'revision': DatabaseSchema.firstProjectRevision,
        };
        final reference = _reference(key);
        await _transaction((transaction) async {
          if ((await transaction.get(reference)).exists) {
            throw const DatabaseFailure(DatabaseIssue.alreadyExists);
          }
          transaction.set(reference, data);
        });
      });

  @override
  Future<DatabaseRead<DatabaseDocument>> read(
    DocumentKey key, {
    DatabaseReadSource source = DatabaseReadSource.server,
  }) => _operation(() async {
    final snapshot = await _reference(key).get(_options(source));
    final metadata = _metadata(snapshot.metadata);
    return DatabaseRead(
      value: snapshot.exists ? _document(key, snapshot, metadata) : null,
      metadata: metadata,
    );
  });

  @override
  Future<DatabasePage<DatabaseDocument>> query(
    DatabaseQuery query, {
    DatabaseReadSource source = DatabaseReadSource.server,
    DatabaseCursor? after,
  }) => _operation(() async {
    Query<Map<String, dynamic>> request = _firestore.collection(
      query.collectionPath,
    );
    for (final filter in query.filters) {
      final field = filter.field.name;
      final value = filter.value;
      request = switch (filter.comparison) {
        DatabaseComparison.equal => request.where(field, isEqualTo: value),
        DatabaseComparison.lessThan => request.where(field, isLessThan: value),
        DatabaseComparison.lessThanOrEqual => request.where(
          field,
          isLessThanOrEqualTo: value,
        ),
        DatabaseComparison.greaterThan => request.where(
          field,
          isGreaterThan: value,
        ),
        DatabaseComparison.greaterThanOrEqual => request.where(
          field,
          isGreaterThanOrEqualTo: value,
        ),
      };
    }

    for (final order in query.orderBy) {
      request = request.orderBy(order.field.name, descending: order.descending);
    }
    request = request.orderBy(FieldPath.documentId);
    if (after != null) {
      if (after is! _FirestoreCursor ||
          !identical(after.owner, this) ||
          !after.query.sameShape(query)) {
        throw const DatabaseFailure(DatabaseIssue.invalidArgument);
      }
      request = request.startAfter(after.values);
    }

    final page = await request.limit(query.limit).get(_options(source));
    final metadata = _metadata(page.metadata);
    final records = [
      for (final snapshot in page.docs)
        _document(
          query.keyFor(snapshot.id),
          snapshot,
          _metadata(snapshot.metadata),
        ),
    ];
    // Cursor values come directly from the SDK snapshot to preserve timestamp
    // precision and the document-ID tie breaker.
    final canContinue =
        metadata.isServerConfirmed && records.length == query.limit;
    final cursor = canContinue
        ? _FirestoreCursor(this, query, [
            for (final order in query.orderBy)
              page.docs.last.get(order.field.name),
            page.docs.last.id,
          ])
        : null;
    return DatabasePage(
      records: records,
      metadata: metadata,
      nextCursor: cursor,
    );
  });

  @override
  Future<void> update(
    DocumentKey key,
    Map<String, Object?> fields, {
    int? expectedRevision,
  }) => _operation(() async {
    _validateFields(fields);
    if (fields.containsKey('ownerUid')) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    final patch = <String, Object?>{
      ...fields,
      'updatedAt': FieldValue.serverTimestamp(),
      if (expectedRevision != null) 'revision': expectedRevision + 1,
    };
    await _change(key, expectedRevision, (transaction, reference) {
      transaction.update(reference, patch);
    });
  });

  @override
  Future<void> delete(DocumentKey key, {int? expectedRevision}) => _operation(
    () => _change(key, expectedRevision, (transaction, reference) {
      transaction.delete(reference);
    }),
  );

  Future<void> _change(
    DocumentKey key,
    int? expectedRevision,
    void Function(Transaction, DocumentReference<Map<String, dynamic>>)
    applyChange,
  ) async {
    if (key.collection.versioned
        ? expectedRevision == null ||
              expectedRevision < DatabaseSchema.firstProjectRevision
        : expectedRevision != null) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }

    final reference = _reference(key);
    await _transaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) throw const DatabaseFailure(DatabaseIssue.notFound);
      final data = snapshot.data();
      if (data == null ||
          data['schemaVersion'] != DatabaseSchema.version ||
          data['schemaVersion'] is! int) {
        throw const DatabaseFailure(DatabaseIssue.malformedRecord);
      }
      if (expectedRevision != null) {
        final revision = data['revision'];
        if (revision is! int ||
            revision < DatabaseSchema.firstProjectRevision) {
          throw const DatabaseFailure(DatabaseIssue.malformedRecord);
        }
        if (revision != expectedRevision) {
          throw const DatabaseFailure(DatabaseIssue.conflict);
        }
      }
      applyChange(transaction, reference);
    });
  }

  Future<void> _transaction(Future<void> Function(Transaction) handler) async {
    Object? callbackError;
    StackTrace? callbackStack;
    try {
      await _firestore.runTransaction((transaction) async {
        callbackError = null;
        callbackStack = null;
        try {
          await handler(transaction);
        } on Object catch (error, stack) {
          // The Web SDK can lose the Dart error type across its JS bridge.
          // Rethrow inside the callback so the SDK still aborts or retries.
          callbackError = error;
          callbackStack = stack;
          rethrow;
        }
      });
    } on Object {
      final error = callbackError;
      if (error != null) Error.throwWithStackTrace(error, callbackStack!);
      rethrow;
    }
  }

  void _validateFields(Map<String, Object?> fields) {
    if (fields.isEmpty ||
        fields.keys.any(
          (name) => _managedFields.contains(name) || !_fieldName.hasMatch(name),
        )) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
  }

  GetOptions _options(DatabaseReadSource source) => GetOptions(
    source: switch (source) {
      DatabaseReadSource.server => Source.server,
      DatabaseReadSource.cache => Source.cache,
      DatabaseReadSource.serverAndCache => Source.serverAndCache,
    },
  );

  DatabaseDocument _document(
    DocumentKey key,
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    DatabaseMetadata metadata,
  ) {
    final data = snapshot.data();
    if (data == null) {
      throw const DatabaseFailure(DatabaseIssue.malformedRecord);
    }
    return DatabaseDocument(key, {
      for (final entry in data.entries) entry.key: _decodeValue(entry.value),
    }, metadata);
  }

  Object? _decodeValue(Object? value) => switch (value) {
    Timestamp() => value.toDate().toUtc(),
    List<Object?>() => List<Object?>.unmodifiable(value.map(_decodeValue)),
    Map<String, Object?>() => Map<String, Object?>.unmodifiable({
      for (final entry in value.entries) entry.key: _decodeValue(entry.value),
    }),
    _ => value,
  };

  DatabaseMetadata _metadata(SnapshotMetadata metadata) => DatabaseMetadata(
    isFromCache: metadata.isFromCache,
    hasPendingWrites: metadata.hasPendingWrites,
  );

  Future<T> _operation<T>(Future<T> Function() execute) async {
    try {
      return await execute();
    } on FirebaseException catch (error) {
      throw DatabaseFailure(switch (error.code) {
        'permission-denied' => DatabaseIssue.permissionDenied,
        'unauthenticated' => DatabaseIssue.unauthenticated,
        'invalid-argument' => DatabaseIssue.invalidArgument,
        'not-found' => DatabaseIssue.notFound,
        'already-exists' => DatabaseIssue.alreadyExists,
        'aborted' => DatabaseIssue.conflict,
        'unavailable' || 'deadline-exceeded' => DatabaseIssue.unavailable,
        'failed-precondition' => DatabaseIssue.failedPrecondition,
        _ => DatabaseIssue.unexpected,
      });
    } on ArgumentError {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
  }
}

final class _FirestoreCursor implements DatabaseCursor {
  _FirestoreCursor(this.owner, this.query, this.values);

  final FirestoreDatabaseHelper owner;
  final DatabaseQuery query;
  final List<Object?> values;
}
