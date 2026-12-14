import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/firebase/firebase_environment.dart';
import '../../../core/firebase/private_media_bytes.dart'
    if (dart.library.js_interop) '../../../core/firebase/private_media_bytes_web.dart';
import '../domain/project_documentation.dart';
import '../domain/project_media_store.dart';

String projectMediaPath(String uid, String projectId, String mediaId) {
  if (uid.isEmpty ||
      uid.contains('/') ||
      projectId.isEmpty ||
      projectId.contains('/') ||
      !validDocumentationId(mediaId)) {
    throw const ProjectMediaFailure(ProjectMediaIssue.unavailable);
  }
  return 'private/$uid/projects/$projectId/$mediaId';
}

final class FirebaseProjectMediaStore implements ProjectMediaStore {
  FirebaseProjectMediaStore(this._storage, this._scope, this._configuration);

  final FirebaseStorage _storage;
  final DatabaseAccountScope _scope;
  final FirebaseEmulatorConfiguration _configuration;

  @override
  Future<String> stageImage({
    required String projectId,
    required String mediaId,
    required ProjectImage image,
    required void Function(double) onProgress,
  }) => _scope.run(() async {
    final path = projectMediaPath(_scope.uid, projectId, mediaId);
    final task = _storage
        .ref(path)
        .putData(
          image.bytes,
          SettableMetadata(
            contentType: image.contentType,
            cacheControl: 'private, no-store',
          ),
        );
    final events = task.snapshotEvents.listen(
      (snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
        }
      },
      onError: (Object _) {
        // The upload task supplies the same failure to the save operation.
      },
    );
    try {
      await task.timeout(const Duration(seconds: 45));
      return path;
    } on TimeoutException {
      try {
        await task.cancel().timeout(const Duration(seconds: 5));
      } on Object {
        // The durable ticket keeps the object eligible for cleanup.
      }
      throw const ProjectMediaFailure(ProjectMediaIssue.interrupted);
    } on FirebaseException catch (error) {
      throw ProjectMediaFailure(
        error.code == 'canceled'
            ? ProjectMediaIssue.interrupted
            : ProjectMediaIssue.unavailable,
      );
    } finally {
      await events.cancel();
    }
  });

  @override
  Future<Uint8List> readImage({
    required String projectId,
    required String mediaId,
  }) => _scope.run(() async {
    try {
      final bytes = await readPrivateMediaBytes(
        _storage,
        _configuration,
        projectMediaPath(_scope.uid, projectId, mediaId),
        ProjectImage.maxBytes,
      ).timeout(const Duration(seconds: 15));
      if (bytes == null) {
        throw const ProjectMediaFailure(ProjectMediaIssue.unavailable);
      }
      return ProjectImage.fromBytes(bytes).bytes;
    } on Object {
      throw const ProjectMediaFailure(ProjectMediaIssue.unavailable);
    }
  });

  @override
  Future<void> discardStagedImage(String objectPath) => _scope.run(() async {
    final parts = objectPath.split('/');
    if (parts.length != 5 ||
        projectMediaPath(_scope.uid, parts[3], parts[4]) != objectPath) {
      throw const ProjectMediaFailure(ProjectMediaIssue.unavailable);
    }
    try {
      await _storage
          .ref(objectPath)
          .delete()
          .timeout(const Duration(seconds: 15));
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') {
        throw const ProjectMediaFailure(ProjectMediaIssue.unavailable);
      }
    } on TimeoutException {
      throw const ProjectMediaFailure(ProjectMediaIssue.unavailable);
    }
  });
}
