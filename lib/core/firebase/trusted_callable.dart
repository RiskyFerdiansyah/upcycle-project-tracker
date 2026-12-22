import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../database/database_types.dart';
import '../firebase/firebase_environment.dart';

enum LocalCommand { privateProjectStructure, communityPublication, education }

/// Authenticated, loopback-only callable transport.
final class TrustedCallable {
  TrustedCallable(
    this._auth,
    FirebaseEmulatorConfiguration config,
    LocalCommand command,
  ) : _endpoint = Uri(
        scheme: 'http',
        host: config.host,
        port: config.functionsPort,
        path:
            '/${FirebaseEmulatorConfiguration.projectId}/us-central1/${command.name}',
      );

  final FirebaseAuth _auth;
  final Uri _endpoint;

  Future<Map<String, Object?>> run({
    required String uid,
    required String operation,
    String? projectId,
    int? revision,
    Map<String, Object?> fields = const {},
  }) async {
    final user = _auth.currentUser;
    if (user?.uid != uid) {
      throw const DatabaseFailure(DatabaseIssue.accountChanged);
    }
    try {
      final token = await user!.getIdToken();
      if (_auth.currentUser?.uid != uid) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      if (token == null || token.isEmpty) {
        throw const DatabaseFailure(DatabaseIssue.unauthenticated);
      }
      final client = http.Client();
      try {
        final request = http.Request('POST', _endpoint)
          ..followRedirects = false
          ..headers.addAll({
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          })
          ..body = jsonEncode({
            'data': {
              'operation': operation,
              'projectId': ?projectId,
              'revision': ?revision,
              ...fields,
            },
          });
        final response = await client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(
              Duration(
                seconds: _endpoint.path.endsWith('/communityPublication')
                    ? 40
                    : 10,
              ),
            );
        if (_auth.currentUser?.uid != uid) {
          throw const DatabaseFailure(DatabaseIssue.accountChanged);
        }
        final body = jsonDecode(utf8.decode(response.bodyBytes));
        if (response.statusCode == 200 &&
            body is Map<String, Object?> &&
            body['result'] is Map<String, Object?>) {
          return body['result']! as Map<String, Object?>;
        }
        final error = body is Map<String, Object?> ? body['error'] : null;
        if (error is Map<String, Object?>) {
          throw DatabaseFailure(
            _issue(error['status'], error['details']),
            reason: error['details'] is String
                ? error['details'] as String
                : null,
          );
        }
        throw const DatabaseFailure(DatabaseIssue.unavailable);
      } finally {
        client.close();
      }
    } on FormatException {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    } on http.ClientException {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    } on TimeoutException {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    } on FirebaseAuthException {
      throw const DatabaseFailure(DatabaseIssue.unauthenticated);
    }
  }

  DatabaseIssue _issue(Object? status, Object? details) => switch (status) {
    'INVALID_ARGUMENT' => DatabaseIssue.invalidArgument,
    'NOT_FOUND' => DatabaseIssue.notFound,
    'ALREADY_EXISTS' => DatabaseIssue.alreadyExists,
    'ABORTED' => DatabaseIssue.conflict,
    'PERMISSION_DENIED' => DatabaseIssue.permissionDenied,
    'UNAUTHENTICATED' => DatabaseIssue.unauthenticated,
    'FAILED_PRECONDITION' => switch (details) {
      'empty-checklist' => DatabaseIssue.emptyChecklist,
      'incomplete-checklist' => DatabaseIssue.incompleteChecklist,
      _ => DatabaseIssue.failedPrecondition,
    },
    _ => DatabaseIssue.unavailable,
  };
}
