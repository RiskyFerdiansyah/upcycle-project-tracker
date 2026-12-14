import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../domain/session_repository.dart';

/// An in-memory fixture for explicit prototype runs and isolated tests.
class DemoAccountStore implements SessionRepository {
  static const accountRole = communityMemberLabel;

  final ValueNotifier<int> revision = ValueNotifier(0);
  final _identities = StreamController<String?>.broadcast();
  final _salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
  String _name = '';
  String _email = '';
  Digest? _passwordDigest;
  bool _isDeleted = false;
  int _accountGeneration = 0;
  String? _accountId;

  String get name => _name;
  String get email => _email;
  String get role => accountRole;

  AppSession? get currentSession => switch (_accountId) {
    final id? => AppSession(accountId: id, displayName: name, email: email),
    null => null,
  };

  @override
  Stream<String?> watchAccountId() => Stream.multi((events) {
    events.add(_accountId);
    final subscription = _identities.stream.listen(events.add);
    events.onCancel = subscription.cancel;
  });

  @override
  Future<AppSession> restore(String accountId) async {
    if (_accountId != accountId) {
      throw const AuthFailure(AuthIssue.sessionChanged);
    }
    return currentSession!;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (_isDeleted) throw const AuthFailure(AuthIssue.deletedDemoAccount);
    if (email.trim().toLowerCase() != _email.toLowerCase() ||
        _digest(password) != _passwordDigest) {
      throw const AuthFailure(AuthIssue.invalidCredentials);
    }
    _setAccount('demo-$_accountGeneration');
  }

  void updateProfile({required String name, required String email}) {
    _name = name.trim();
    _email = email.trim();
    revision.value++;
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _passwordDigest = _digest(password);
    _isDeleted = false;
    _accountGeneration++;
    updateProfile(name: name, email: email);
    _setAccount('demo-$_accountGeneration');
  }

  Digest _digest(String password) =>
      sha256.convert([..._salt, ...utf8.encode(password)]);

  void _setAccount(String? id) {
    _accountId = id;
    _identities.add(id);
  }

  @override
  Future<void> signOut() async => _setAccount(null);

  void deleteAccount() {
    _isDeleted = true;
    _passwordDigest = null;
    _setAccount(null);
    revision.value++;
  }

  @override
  Future<void> sendPasswordReset(String email) async =>
      throw const AuthFailure(AuthIssue.unavailable);

  @override
  Future<void> sendAccountPasswordReset(
    String accountId,
    String password,
  ) async => throw const AuthFailure(AuthIssue.unavailable);

  @override
  Future<void> sendVerification(String accountId) async =>
      throw const AuthFailure(AuthIssue.unavailable);

  @override
  Future<bool> checkEmailVerified(String accountId) async => false;

  void dispose() {
    revision.dispose();
    unawaited(_identities.close());
  }
}
