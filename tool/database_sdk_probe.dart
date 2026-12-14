import 'dart:async';
import 'dart:js_interop';

import 'package:dart_application/app/firebase_bootstrap.dart';
import 'package:dart_application/core/database/database_providers.dart';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/core/firebase/firebase_services.dart';
import 'package:dart_application/features/profile/domain/user_record.dart';
import 'package:dart_application/features/profile/domain/user_repository.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/features/projects/domain/project_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@JS('upcycleDatabaseProbeResult')
external set probeResult(JSString status);

@JS('upcycleDatabaseProbeFixtures')
external set probeFixtures(JSArray<JSString> paths);

void main() => runApp(
  const ProviderScope(child: FirebaseBootstrap(child: _DatabaseProbe())),
);

class _DatabaseProbe extends ConsumerStatefulWidget {
  const _DatabaseProbe();

  @override
  ConsumerState<_DatabaseProbe> createState() => _DatabaseProbeState();
}

class _DatabaseProbeState extends ConsumerState<_DatabaseProbe> {
  final _fixtures = <JSString>[];
  final _accounts = <({String email, String password})>[];
  final _passed = <String>[];
  String _status = 'Checking DatabaseHelper against the local emulator';
  String _stage = 'Firebase initialization';

  @override
  void initState() {
    super.initState();
    ref.listenManual(databaseAccountScopeProvider, (_, _) {});
    unawaited(Future<void>.microtask(_run));
  }

  Future<void> _run() async {
    try {
      final services = (await ref.read(firebaseServicesProvider.future))!;
      await _verify(services.auth).timeout(const Duration(seconds: 70));
      _status = 'PASS ${_passed.length} SDK scenarios\n${_passed.join('\n')}';
    } on DatabaseFailure catch (failure) {
      _status = 'FAIL $_stage (${failure.issue.name})';
    } catch (error) {
      _status = 'FAIL $_stage (${error.runtimeType})';
    } finally {
      probeResult = _status.toJS;
      if (mounted) setState(() {});
    }
  }

  Future<void> _verify(FirebaseAuth auth) async {
    final database = await ref.read(databaseHelperProvider.future);
    final run = DateTime.now().microsecondsSinceEpoch;
    try {
      _stage = 'owner initialization';
      final owner = await _register(auth, 'owner-$run');
      final ownerScope = (await _scope(owner.id))!;
      final first = DocumentKey.standaloneProject(owner, 'first');
      final second = DocumentKey.standaloneProject(owner, 'second');
      final absent = DocumentKey.standaloneProject(owner, 'absent');

      await _check('Own missing profile, create, read and update', () async {
        final missing = await database.read(owner);
        _require(missing.value == null && missing.metadata.isServerConfirmed);
        await database.create(owner, {
          'displayName': 'Synthetic owner',
          'lastWorkspace': 'community',
          'accountStatus': 'active',
        });
        await database.update(
          owner,
          const UserProfilePatch(bio: 'Fixture').toMap(),
        );
        final read = await database.read(owner);
        _require(read.metadata.isServerConfirmed);
        _require(UserRecord.fromDocument(read.value!).bio == 'Fixture');
      });

      Map<String, Object?> draft(String title) => {
        ...ProjectDraft(title: title, description: '').toMap(),
        'ownerUid': owner.id,
        'origin': 'original',
        'progressStatus': 'not_started',
        'completedSteps': 0,
        'totalSteps': 0,
      };

      await _check(
        'Draft creation, typed round trip and duplicate transaction',
        () async {
          _track(first);
          _track(second);
          await database.create(first, draft('First'));
          await database.create(second, draft('Second'));
          await _expect(
            DatabaseIssue.alreadyExists,
            () => database.create(first, draft('Duplicate')),
          );
          final read = await database.read(first);
          final record = ProjectRecord.fromDocument(read.value!);
          _require(
            read.metadata.isServerConfirmed &&
                record.revision == 1 &&
                record.title == 'First' &&
                record.owner == owner,
          );
          _require(record.metadata.createdAt == record.metadata.updatedAt);
        },
      );

      DatabaseQuery ownerQuery({bool progress = false}) => DatabaseQuery(
        DatabaseCollection.projects,
        filters: [
          (
            field: DatabaseField.ownerUid,
            comparison: DatabaseComparison.equal,
            value: owner.id,
          ),
          if (progress)
            (
              field: DatabaseField.progressStatus,
              comparison: DatabaseComparison.equal,
              value: 'not_started',
            ),
        ],
        orderBy: [(field: DatabaseField.updatedAt, descending: true)],
        limit: 1,
      );

      await _check(
        'Owner and progress queries page across both drafts',
        () async {
          for (final query in [ownerQuery(), ownerQuery(progress: true)]) {
            final page = await database.query(query);
            _require(
              page.metadata.isServerConfirmed && page.nextCursor != null,
            );
            final next = await database.query(query, after: page.nextCursor);
            _require(next.metadata.isServerConfirmed);
            final seen = {page.records.single.key, next.records.single.key};
            _require(seen.contains(first) && seen.contains(second));
          }
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.query(DatabaseQuery(DatabaseCollection.projects)),
          );
        },
      );

      await _check(
        'Next revision succeeds and stale writes return conflict',
        () async {
          await database.update(first, {
            'title': 'Edited',
          }, expectedRevision: 1);
          await _expect(
            DatabaseIssue.conflict,
            () =>
                database.update(first, {'title': 'Stale'}, expectedRevision: 1),
          );
          await _expect(
            DatabaseIssue.conflict,
            () => database.delete(first, expectedRevision: 1),
          );
          final read = await database.read(first);
          final current = ProjectRecord.fromDocument(read.value!);
          _require(current.revision == 2 && current.title == 'Edited');
        },
      );

      await _check(
        'Rules reject protected project and profile updates',
        () async {
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.update(first, {
              'publicationId': 'synthetic',
            }, expectedRevision: 2),
          );
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.update(owner, {'educatorVerified': true}),
          );
        },
      );

      await _check('Eligible deletion and missing draft metadata', () async {
        await database.delete(second, expectedRevision: 1);
        final read = await database.read(second);
        _require(read.value == null && read.metadata.isServerConfirmed);
        await _expect(
          DatabaseIssue.notFound,
          () => database.delete(second, expectedRevision: 1),
        );
      });

      await _check(
        'Sign-out invalidates the scope and denies reads and writes',
        () async {
          final completion = Completer<String>();
          final stale = _expect(
            DatabaseIssue.accountChanged,
            () => ownerScope.run(() => completion.future),
          );
          await auth.signOut();
          await _scope(null);
          completion.complete('old account result');
          await stale;
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.read(first),
          );
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.update(first, {
              'title': 'Denied',
            }, expectedRevision: 2),
          );
        },
      );

      await _check(
        'Second UID cannot see, query, edit or delete owner data',
        () async {
          final other = await _register(auth, 'other-$run');
          await _scope(other.id);
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.read(owner),
          );
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.read(first),
          );
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.read(absent),
          );
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.query(ownerQuery()),
          );
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.update(first, {
              'title': 'Denied',
            }, expectedRevision: 2),
          );
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.delete(first, expectedRevision: 2),
          );
          final forged = DocumentKey.standaloneProject(other, 'forged');
          _track(forged);
          await _expect(
            DatabaseIssue.permissionDenied,
            () => database.create(forged, draft('Forged owner')),
          );
        },
      );
    } finally {
      final verificationStage = _stage;
      _stage = 'synthetic Auth cleanup';
      for (final account in _accounts.reversed) {
        final credential = await auth.signInWithEmailAndPassword(
          email: account.email,
          password: account.password,
        );
        await credential.user!.delete();
      }
      _stage = verificationStage;
    }
  }

  Future<DocumentKey> _register(FirebaseAuth auth, String fixture) async {
    final email = '$fixture@example.test';
    final password = 'upcycle-synthetic-$fixture';
    final credential = await auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    _accounts.add((email: email, password: password));
    final key = DocumentKey(DatabaseCollection.users, credential.user!.uid);
    _track(key);
    return key;
  }

  Future<DatabaseAccountScope?> _scope(String? uid) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final scope = ref.read(databaseAccountScopeProvider);
      final identity = ref.read(databaseUidProvider).asData;
      if (identity != null && identity.value == uid && scope?.uid == uid) {
        return scope;
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    throw StateError('Database scope timed out');
  }

  void _track(DocumentKey key) {
    _fixtures.add(key.path.toJS);
    probeFixtures = _fixtures.toJS;
  }

  Future<void> _check(String label, Future<void> Function() verify) async {
    _stage = label;
    await verify();
    _passed.add(label);
  }

  Future<void> _expect(
    DatabaseIssue issue,
    Future<Object?> Function() operation,
  ) async {
    try {
      await operation().timeout(const Duration(seconds: 12));
    } on DatabaseFailure catch (error) {
      if (error.issue == issue) return;
      rethrow;
    }
    throw StateError('Expected ${issue.name}');
  }

  void _require(bool condition) {
    if (!condition) throw StateError('Probe assertion failed');
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(child: Text(_status, textAlign: TextAlign.center)),
    ),
  );
}
