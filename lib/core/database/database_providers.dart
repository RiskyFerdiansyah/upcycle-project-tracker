import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase/firebase_environment.dart';
import '../firebase/firebase_services.dart';
import 'database_helper.dart';
import 'database_types.dart';
import 'firestore_database_helper.dart';

final databaseHelperProvider = FutureProvider<DatabaseHelper>((ref) async {
  try {
    final services = await ref.watch(firebaseServicesProvider.future);
    if (services == null) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    return FirestoreDatabaseHelper(services.firestore);
  } on FirebaseSetupFailure {
    throw const DatabaseFailure(DatabaseIssue.unavailable);
  }
}, retry: (_, _) => null);

/// Database identity comes from Firebase Auth. The prototype session is separate.
final databaseUidProvider = StreamProvider<String?>(
  (ref) => _databaseUids(ref.watch(firebaseServicesProvider.future)),
);

Stream<String?> _databaseUids(
  Future<FirebaseServices?> pendingServices,
) async* {
  final services = await pendingServices;
  if (services == null) {
    yield null;
    return;
  }
  yield* services.auth.authStateChanges().map((user) => user?.uid).distinct();
}

/// Account-scoped repositories reject operations and results after a UID change.
final databaseAccountScopeProvider = Provider<DatabaseAccountScope?>((ref) {
  final uid = ref.watch(databaseUidProvider).asData?.value;
  if (uid == null) return null;
  final scope = DatabaseAccountScope._(uid);
  ref.onDispose(scope._expire);
  ref.listen(databaseUidProvider, (_, next) {
    if (next.asData?.value != uid) {
      scope._expire();
      // A quick sign-out and sign-in as the same UID must not reuse the
      // expired scope if both events arrive before the next repository read.
      ref.invalidateSelf();
    }
  });
  return scope;
});

final class DatabaseAccountScope {
  DatabaseAccountScope._(this.uid) : _currentUid = null;

  /// Used during identity bootstrap before the app session is ready.
  DatabaseAccountScope.forCurrentUid(this.uid, this._currentUid);

  final String uid;
  final String? Function()? _currentUid;
  bool _active = true;

  void _expire() => _active = false;

  Future<T> run<T>(Future<T> Function() operation) async {
    _checkActive();
    try {
      return await operation();
    } finally {
      _checkActive();
    }
  }

  void _checkActive() {
    if (!_active || (_currentUid != null && _currentUid() != uid)) {
      throw const DatabaseFailure(DatabaseIssue.accountChanged);
    }
  }
}
