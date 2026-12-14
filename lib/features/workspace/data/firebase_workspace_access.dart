import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../domain/workspace_access.dart';

final class FirebaseWorkspaceAccess implements WorkspaceAccessSource {
  FirebaseWorkspaceAccess(this._auth);

  final FirebaseAuth _auth;

  @override
  Future<WorkspaceAccess> readCurrent(String uid) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != uid) return noEducationAccess;
    try {
      final token = await user
          .getIdTokenResult(true)
          .timeout(const Duration(seconds: 8));
      if (_auth.currentUser?.uid != uid || token.claims?['sub'] != uid) {
        return noEducationAccess;
      }
      return workspaceAccessFromClaims(token.claims);
    } on FirebaseAuthException {
      return noEducationAccess;
    } on TimeoutException {
      return noEducationAccess;
    }
  }
}
