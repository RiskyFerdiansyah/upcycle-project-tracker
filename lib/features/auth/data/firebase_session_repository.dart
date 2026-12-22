import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/trusted_callable.dart';
import '../../profile/data/firestore_user_repository.dart';
import '../domain/auth_validation.dart';
import '../domain/session_repository.dart';

final class FirebaseSessionRepository implements SessionRepository {
  FirebaseSessionRepository(this._auth, this._database, {this.loginObserver});
  final TrustedCallable? loginObserver;

  final FirebaseAuth _auth;
  final Future<DatabaseHelper> _database;
  Future<void>? _registration;

  @override
  Stream<String?> watchAccountId() => _auth
      .authStateChanges()
      .map((user) => user?.uid)
      .distinct()
      .handleError(_translateAuthError);

  @override
  Future<AppSession> restore(String accountId) async {
    // Firebase emits the UID before registration has saved the display name.
    await _registration;
    final user = _user(accountId);
    final scope = DatabaseAccountScope.forCurrentUid(
      accountId,
      () => _auth.currentUser?.uid,
    );
    final name = user.displayName;
    try {
      final profile = await _database
          .then((database) {
            return FirestoreUserRepository(database, scope).ensureMyProfile(
              AuthValidation.name(name) == null
                  ? name!.trim()
                  : communityMemberLabel,
            );
          })
          .timeout(const Duration(seconds: 15));
      final current = _user(accountId);
      return AppSession(
        accountId: current.uid,
        displayName: profile.displayName,
        email: current.email ?? '',
        emailVerified: current.emailVerified,
        profile: profile,
      );
    } on TimeoutException {
      throw const AuthFailure(AuthIssue.identityUnavailable);
    } on DatabaseFailure {
      throw const AuthFailure(AuthIssue.identityUnavailable);
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) =>
      _request(() async {
        final result = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        final uid = result.user?.uid;
        if (uid != null && loginObserver != null) unawaited(_observe(uid));
      });

  // Never infer logins from restoration, token refresh or a rebuilt screen.
  Future<void> _observe(String uid) async {
    try {
      await loginObserver!.run(
        uid: uid,
        operation: 'recordLogin',
        fields: const {},
      );
    } on DatabaseFailure {
      // Absence of a synthetic grant or a failed observation cannot block sign-in.
    }
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final done = Completer<void>();
    _registration = done.future;
    try {
      await _request(() async {
        final credentials = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final uid = credentials.user?.uid;
        if (uid == null) throw const AuthFailure(AuthIssue.sessionChanged);
        await _user(uid).updateDisplayName(name);
      });
    } finally {
      _registration = null;
      done.complete();
    }
  }

  @override
  Future<void> signOut() => _request(_auth.signOut);

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found' && error.code != 'user-disabled') {
        _translateAuthError(error);
      }
    }
  }

  @override
  Future<void> sendAccountPasswordReset(String accountId, String password) =>
      _request(() async {
        final user = _user(accountId);
        final email = user.email;
        if (email == null) {
          throw const AuthFailure(AuthIssue.identityUnavailable);
        }
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
        _user(accountId);
        await sendPasswordReset(email);
      });

  @override
  Future<void> sendVerification(String accountId) =>
      _request(() => _user(accountId).sendEmailVerification());

  @override
  Future<bool> checkEmailVerified(String accountId) => _request(() async {
    await _user(accountId).reload();
    return _user(accountId).emailVerified;
  });

  User _user(String uid) {
    final user = _auth.currentUser;
    if (user == null || user.uid != uid) {
      throw const AuthFailure(AuthIssue.sessionChanged);
    }
    return user;
  }

  Future<T> _request<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on FirebaseAuthException catch (error) {
      _translateAuthError(error);
    }
  }

  Never _translateAuthError(Object error) {
    final code = error is FirebaseAuthException ? error.code : null;
    throw AuthFailure(switch (code) {
      'invalid-email' => AuthIssue.invalidEmail,
      'invalid-credential' ||
      'invalid-login-credentials' ||
      'wrong-password' ||
      'user-not-found' ||
      'user-disabled' => AuthIssue.invalidCredentials,
      'weak-password' => AuthIssue.weakPassword,
      'email-already-in-use' => AuthIssue.emailInUse,
      'network-request-failed' ||
      'timeout' ||
      'internal-error' => AuthIssue.unavailable,
      'too-many-requests' => AuthIssue.tooManyRequests,
      'user-token-expired' || 'invalid-user-token' => AuthIssue.sessionChanged,
      _ => AuthIssue.unexpected,
    });
  }
}
