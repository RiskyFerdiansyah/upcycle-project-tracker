// FlutterFire marks some SDK types @sealed. These test-only doubles record
// calls and never enter the SDK. The emulator probe exercises the real types.
// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/core/database/firestore_database_helper.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _failure(DatabaseIssue issue) =>
    isA<DatabaseFailure>().having((failure) => failure.issue, 'issue', issue);

class _Metadata extends Fake implements SnapshotMetadata {
  _Metadata({this.isFromCache = false, this.hasPendingWrites = false});

  @override
  final bool isFromCache;

  @override
  final bool hasPendingWrites;
}

class _Document extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Document(this.id, this._fields, this.metadata);

  @override
  final String id;
  final Map<String, dynamic>? _fields;

  @override
  final SnapshotMetadata metadata;

  @override
  bool get exists => _fields != null;

  @override
  Map<String, dynamic>? data() => _fields;

  @override
  dynamic get(Object field) => _fields![field];
}

class _QueryDocument extends _Document
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _QueryDocument(super.id, Map<String, dynamic> super._fields, super.metadata);

  @override
  Map<String, dynamic> data() => super.data()!;
}

class _Page extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  _Page(this.docs, this.metadata);

  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;

  @override
  final SnapshotMetadata metadata;
}

class _Firestore extends Fake implements FirebaseFirestore {
  final records = <String, Map<String, dynamic>>{};
  final calls = <Object>[];
  SnapshotMetadata metadata = _Metadata();
  List<QueryDocumentSnapshot<Map<String, dynamic>>> page = [];
  FirebaseException? error;
  FirebaseException? transactionReadError;
  bool wrapsCallbackErrors = false;
  void Function()? beforeCommit;

  void _checkError() {
    final failure = error;
    if (failure != null) throw failure;
  }

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    _checkError();
    calls.add(('collection', collectionPath));
    return _Collection(this, collectionPath);
  }

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    _checkError();
    var transaction = _Transaction(this);
    Future<T> runHandler(_Transaction transaction) async {
      try {
        return await transactionHandler(transaction);
      } on Object {
        if (wrapsCallbackErrors) {
          throw StateError('SDK bridge dropped the callback error type');
        }
        rethrow;
      }
    }

    var result = await runHandler(transaction);
    final concurrentChange = beforeCommit;
    if (concurrentChange != null) {
      beforeCommit = null;
      concurrentChange();
      transaction = _Transaction(this);
      result = await runHandler(transaction);
    }
    for (final operation in transaction.writes) {
      operation();
    }
    return result;
  }
}

class _Reference extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _Reference(this.store, this.path);

  final _Firestore store;

  @override
  final String path;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    store.calls.add(('get', path, options?.source));
    return _Document(path.split('/').last, store.records[path], store.metadata);
  }
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.store, this.path);

  final _Firestore store;

  @override
  final String path;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _Reference(store, '${this.path}/$path');

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    store.calls.add(('where', field, isEqualTo, isGreaterThanOrEqualTo));
    return this;
  }

  @override
  Query<Map<String, dynamic>> orderBy(Object field, {bool descending = false}) {
    store.calls.add(('orderBy', field, descending));
    return this;
  }

  @override
  Query<Map<String, dynamic>> startAfter(Iterable<Object?> values) {
    store.calls.add(('after', values.toList()));
    return this;
  }

  @override
  Query<Map<String, dynamic>> limit(int limit) {
    store.calls.add(('limit', limit));
    return this;
  }

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) async {
    store.calls.add(('query', options?.source));
    return _Page(store.page, store.metadata);
  }
}

class _Transaction extends Fake implements Transaction {
  _Transaction(this.store);

  final _Firestore store;
  final writes = <void Function()>[];

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documentReference,
  ) async {
    if (writes.isNotEmpty) throw StateError('Read occurred after a write');
    final failure = store.transactionReadError;
    if (failure != null) throw failure;
    return (await documentReference.get());
  }

  @override
  Transaction set<T>(
    DocumentReference<T> documentReference,
    T data, [
    SetOptions? options,
  ]) {
    writes.add(() {
      store.records[documentReference.path] = Map<String, dynamic>.of(
        data as Map<String, dynamic>,
      );
    });
    return this;
  }

  @override
  Transaction update(
    DocumentReference documentReference,
    Map<Object, Object?> data,
  ) {
    writes.add(() {
      store.records[documentReference.path]!.addAll(
        data.cast<String, Object?>(),
      );
    });
    return this;
  }

  @override
  Transaction delete(DocumentReference documentReference) {
    writes.add(() => store.records.remove(documentReference.path));
    return this;
  }
}

void main() {
  late _Firestore store;
  late FirestoreDatabaseHelper helper;
  final project = DocumentKey(DatabaseCollection.projects, 'project-1');

  setUp(() {
    store = _Firestore();
    helper = FirestoreDatabaseHelper(store);
  });

  test(
    'create stamps schema, timestamps and revision without replacing a record',
    () async {
      await helper.create(project, {
        'ownerUid': 'owner-1',
        'title': 'First draft',
      });
      final stored = store.records[project.path]!;
      expect(stored['ownerUid'], 'owner-1');
      expect(stored['schemaVersion'], 1);
      expect(stored['revision'], 1);
      expect(stored['createdAt'], isA<FieldValue>());
      expect(stored['updatedAt'], isA<FieldValue>());

      await expectLater(
        helper.create(project, {'ownerUid': 'owner-2', 'title': 'Duplicate'}),
        throwsA(_failure(DatabaseIssue.alreadyExists)),
      );
      expect(stored['title'], 'First draft');
    },
  );

  test(
    'user documents use the UID key and common metadata without project revision',
    () async {
      final user = DocumentKey(DatabaseCollection.users, 'owner-1');
      await helper.create(user, {
        'displayName': 'Fixture',
        'lastWorkspace': 'community',
      });
      expect(store.records[user.path]!.containsKey('revision'), isFalse);
      await helper.update(user, {'displayName': 'Updated fixture'});
      expect(store.records[user.path]!['displayName'], 'Updated fixture');
      await helper.delete(user);
      expect(store.records.containsKey(user.path), isFalse);
    },
  );

  test(
    'reads preserve missing, cached and pending states, and normalize timestamps',
    () async {
      final missing = await helper.read(project);
      expect(missing.value, isNull);
      expect(missing.metadata.isServerConfirmed, isTrue);
      expect(store.calls, contains(('get', project.path, Source.server)));

      final at = Timestamp(123, 123000);
      store.records[project.path] = {'createdAt': at, 'title': 'Fixture'};
      store.metadata = _Metadata(isFromCache: true, hasPendingWrites: true);
      final cached = await helper.read(
        project,
        source: DatabaseReadSource.cache,
      );
      expect(cached.metadata.isFromCache, isTrue);
      expect(cached.metadata.hasPendingWrites, isTrue);
      expect(cached.metadata.isServerConfirmed, isFalse);
      expect(cached.value!.fields['createdAt'], at.toDate().toUtc());
      expect(store.calls, contains(('get', project.path, Source.cache)));
    },
  );

  test(
    'project updates and deletes require and validate the expected revision',
    () async {
      await helper.create(project, {'ownerUid': 'owner-1', 'title': 'Initial'});
      await expectLater(
        helper.update(project, {'title': 'Missing revision'}),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
      await expectLater(
        helper.update(project, {
          'ownerUid': 'other-owner',
        }, expectedRevision: 1),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );

      await helper.update(project, {'title': 'Edited'}, expectedRevision: 1);
      expect(store.records[project.path]!['revision'], 2);
      expect(store.records[project.path]!['title'], 'Edited');

      await expectLater(
        helper.delete(project, expectedRevision: 1),
        throwsA(_failure(DatabaseIssue.conflict)),
      );
      expect(store.records.containsKey(project.path), isTrue);
      await helper.delete(project, expectedRevision: 2);
      expect(store.records.containsKey(project.path), isFalse);
      await expectLater(
        helper.update(project, {'title': 'Missing'}, expectedRevision: 2),
        throwsA(_failure(DatabaseIssue.notFound)),
      );
    },
  );

  test(
    'a retried transaction cannot replace a newer project revision',
    () async {
      await helper.create(project, {'ownerUid': 'owner-1', 'title': 'Initial'});
      store.beforeCommit = () => store.records[project.path]!.addAll({
        'revision': 2,
        'title': 'Other writer',
      });
      await expectLater(
        helper.update(project, {'title': 'Stale change'}, expectedRevision: 1),
        throwsA(_failure(DatabaseIssue.conflict)),
      );
      expect(store.records[project.path]!['title'], 'Other writer');
    },
  );

  test(
    'transaction failures survive an SDK bridge that drops their types',
    () async {
      await helper.create(project, {'ownerUid': 'owner-1', 'title': 'Initial'});
      store.wrapsCallbackErrors = true;
      await expectLater(
        helper.delete(project, expectedRevision: 2),
        throwsA(_failure(DatabaseIssue.conflict)),
      );
      store.transactionReadError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
      await expectLater(
        helper.update(project, {'title': 'Denied'}, expectedRevision: 1),
        throwsA(_failure(DatabaseIssue.permissionDenied)),
      );
      expect(store.records[project.path]!['title'], 'Initial');
    },
  );

  test(
    'managed fields and malformed persisted revisions are rejected',
    () async {
      await expectLater(
        helper.create(project, {
          'ownerUid': 'owner/child',
          'title': 'Invalid path',
        }),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
      await expectLater(
        helper.create(project, {
          'ownerUid': 'owner-1',
          'updatedAt': DateTime.utc(2026),
        }),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
      store.records[project.path] = {
        'schemaVersion': 1,
        'revision': 'wrong-type',
      };
      await expectLater(
        helper.delete(project, expectedRevision: 1),
        throwsA(_failure(DatabaseIssue.malformedRecord)),
      );
    },
  );

  test(
    'query builds parameterized filters, order and a precise continuation',
    () async {
      final timestamp = Timestamp(123, 987654321);
      final date = DateTime.utc(2026);
      final query = DatabaseQuery(
        DatabaseCollection.projects,
        filters: [
          (
            field: DatabaseField.ownerUid,
            comparison: DatabaseComparison.equal,
            value: 'owner-1',
          ),
          (
            field: DatabaseField.updatedAt,
            comparison: DatabaseComparison.greaterThanOrEqual,
            value: date,
          ),
        ],
        orderBy: [(field: DatabaseField.updatedAt, descending: true)],
        limit: 2,
      );
      store.page = [
        _QueryDocument('project-a', {'updatedAt': timestamp}, _Metadata()),
        _QueryDocument('project-b', {'updatedAt': timestamp}, _Metadata()),
      ];

      final page = await helper.query(query);
      expect(page.records.map((document) => document.key.id), [
        'project-a',
        'project-b',
      ]);
      expect(page.nextCursor, isNotNull);
      expect(
        store.calls,
        containsAllInOrder([
          ('collection', 'projects'),
          ('where', 'ownerUid', 'owner-1', null),
          ('where', 'updatedAt', null, date),
          ('orderBy', 'updatedAt', true),
          ('orderBy', FieldPath.documentId, false),
          ('limit', 2),
          ('query', Source.server),
        ]),
      );

      store.calls.clear();
      store.page = [];
      final last = await helper.query(query, after: page.nextCursor);
      final cursorCall = store.calls
          .whereType<(String, List<Object?>)>()
          .single;
      expect(cursorCall.$2, [timestamp, 'project-b']);
      expect(last.records, isEmpty);
      expect(last.nextCursor, isNull);
    },
  );

  test(
    'query cursors stay with their originating helper and query shape',
    () async {
      final query = DatabaseQuery(DatabaseCollection.projects, limit: 1);
      store.page = [_QueryDocument('project-a', {}, _Metadata())];
      final page = await helper.query(query);
      expect(page.nextCursor, isNotNull);

      await expectLater(
        helper.query(
          DatabaseQuery(DatabaseCollection.users, limit: 1),
          after: page.nextCursor,
        ),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
      await expectLater(
        FirestoreDatabaseHelper(store).query(query, after: page.nextCursor),
        throwsA(_failure(DatabaseIssue.invalidArgument)),
      );
      store.metadata = _Metadata(isFromCache: true);
      final cached = await helper.query(
        query,
        source: DatabaseReadSource.serverAndCache,
      );
      expect(cached.metadata.isServerConfirmed, isFalse);
      expect(cached.nextCursor, isNull);
    },
  );

  test(
    'Firebase failures map to typed errors without remote diagnostics',
    () async {
      for (final (code, issue) in [
        ('permission-denied', DatabaseIssue.permissionDenied),
        ('unauthenticated', DatabaseIssue.unauthenticated),
        ('unavailable', DatabaseIssue.unavailable),
        ('deadline-exceeded', DatabaseIssue.unavailable),
        ('aborted', DatabaseIssue.conflict),
        ('failed-precondition', DatabaseIssue.failedPrecondition),
        ('invalid-argument', DatabaseIssue.invalidArgument),
        ('not-found', DatabaseIssue.notFound),
        ('unexpected-code', DatabaseIssue.unexpected),
      ]) {
        store.error = FirebaseException(
          plugin: 'cloud_firestore',
          code: code,
          message: 'Fixture backend diagnostic',
        );
        await expectLater(
          helper.read(project),
          throwsA(
            isA<DatabaseFailure>()
                .having((error) => error.issue, 'issue', issue)
                .having(
                  (error) => error.toString(),
                  'message',
                  isNot(contains('Fixture backend diagnostic')),
                ),
          ),
        );
      }
    },
  );
}
