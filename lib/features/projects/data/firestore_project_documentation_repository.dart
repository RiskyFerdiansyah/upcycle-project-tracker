import 'dart:typed_data';

import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../domain/project_documentation.dart';
import '../domain/project_media_store.dart';
import '../domain/project_record.dart';
import '../domain/project_repository.dart';
import 'firebase_project_media_store.dart';

final class FirestoreProjectDocumentationRepository {
  FirestoreProjectDocumentationRepository(
    this._database,
    this._scope,
    this._media,
  );

  final DatabaseHelper _database;
  final DatabaseAccountScope _scope;
  final ProjectMediaStore? _media;

  bool get supportsImages => _media != null;

  /// Project creation and documentation are separate confirmed writes. Always
  /// use the saved parent revision, including after an interrupted upload.
  Future<bool> saveEditorCover({
    required DocumentKey key,
    required ProjectImage? image,
    required ProjectDocumentation? previous,
    required void Function(double) onProgress,
  }) => _scope.run(() async {
    final result = await _database.read(key);
    if (!result.metadata.isServerConfirmed) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    final document = result.value;
    if (document == null) throw const DatabaseFailure(DatabaseIssue.notFound);
    final project = ProjectRecord.fromDocument(document);
    if (project.owner.id != _scope.uid ||
        !project.canEdit ||
        (previous != null && previous.key != _entryKey(key, 'cover'))) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    if (image == null) {
      if (previous == null) {
        throw const DatabaseFailure(DatabaseIssue.invalidArgument);
      }
      return remove(project, previous);
    }
    return save(
      project: project,
      slot: 'cover',
      note: '',
      previous: previous,
      image: image,
      clearImage: false,
      onProgress: onProgress,
    );
  });

  Future<DatabaseRead<ProjectDocumentation>> readCover(DocumentKey project) =>
      _scope.run(
        () async => (await _database.read(
          _entryKey(project, 'cover'),
        )).map(ProjectDocumentation.fromDocument),
      );

  Future<DatabasePage<ProjectDocumentation>> readHistory(
    DocumentKey project, {
    DatabaseCursor? after,
  }) => _scope.run(() async {
    final page = await _database.query(
      DatabaseQuery(
        DatabaseCollection.progressLogs,
        project: project,
        orderBy: const [(field: DatabaseField.createdAt, descending: true)],
        limit: 15,
      ),
      after: after,
    );
    return page.map(ProjectDocumentation.fromDocument);
  });

  Future<Uint8List> readImage(DocumentKey project, String id) =>
      _scope.run(() => _images.readImage(projectId: project.id, mediaId: id));

  /// The marker is permanent so that standalone deletion can never orphan
  /// documentation or an interrupted upload.
  Future<void> _enable(ProjectRecord project) async {
    if (project.owner.id != _scope.uid || !project.canManage) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    if (project.documentationEnabled) return;
    try {
      await _database.update(project.key, {
        'documentationEnabled': true,
      }, expectedRevision: project.revision);
    } on DatabaseFailure catch (failure) {
      if (failure.issue != DatabaseIssue.conflict) rethrow;
      final confirmed = await _database.read(project.key);
      if (!confirmed.metadata.isServerConfirmed ||
          confirmed.value?.fields['documentationEnabled'] != true ||
          confirmed.value?.fields['ownerUid'] != _scope.uid) {
        rethrow;
      }
    }
  }

  /// Returns whether cleanup of replaced media is confirmed. The note or cover
  /// write has already completed when replacement cleanup starts.
  Future<bool> save({
    required ProjectRecord project,
    required String slot,
    required String note,
    required ProjectDocumentation? previous,
    required ProjectImage? image,
    required bool clearImage,
    required void Function(double) onProgress,
  }) => _scope.run(() async {
    final key = _entryKey(project.key, slot);
    final isCover = slot == 'cover';
    final text = note.trim();
    String? mediaId = clearImage ? null : previous?.mediaId;
    final hasImage = image != null || mediaId != null;
    if ((previous != null && previous.key != key) ||
        (isCover ? !hasImage : !validProgressNote(text, hasImage: hasImage))) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }

    // Resolve Storage before opting into managed cleanup if an image is required.
    final images = image == null ? null : _images;
    await _enable(project);
    String? staged;
    try {
      if (image != null) {
        staged = newProjectRequestId();
        await _database.create(_ticketKey(project.key, staged), {
          'authorUid': _scope.uid,
          'slot': slot,
          'contentType': image.contentType,
          'byteCount': image.bytes.length,
          'mediaState': MediaTicketState.staged.name,
        });
        await images!.stageImage(
          projectId: project.key.id,
          mediaId: staged,
          image: image,
          onProgress: onProgress,
        );
        mediaId = staged;
      }
      final fields = {if (!isCover) 'note': text, 'mediaId': mediaId ?? ''};
      if (previous == null) {
        await _database.create(key, fields);
      } else {
        await _database.update(
          key,
          fields,
          expectedRevision: previous.revision,
        );
      }
    } on Object {
      if (staged != null) await _tryCleanup(project.key, staged);
      rethrow;
    }
    final oldImage = previous?.mediaId;
    return oldImage == null ||
        oldImage == mediaId ||
        await _tryCleanup(project.key, oldImage);
  });

  Future<bool> remove(ProjectRecord project, ProjectDocumentation entry) =>
      _scope.run(() async {
        if (project.owner.id != _scope.uid ||
            !project.canManage ||
            entry.key.projectId != project.key.id) {
          throw const DatabaseFailure(DatabaseIssue.permissionDenied);
        }
        await _database.delete(entry.key, expectedRevision: entry.revision);
        final image = entry.mediaId;
        return image == null || await _tryCleanup(project.key, image);
      });

  /// Recover detached uploads and retriable deletions from a bounded batch.
  Future<bool> retryCleanup(ProjectRecord project) => _scope.run(() async {
    if (project.owner.id != _scope.uid || !project.documentationEnabled) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    var confirmed = true;
    for (final state in [MediaTicketState.retired, MediaTicketState.staged]) {
      final aged = DateTime.now().toUtc().subtract(const Duration(hours: 1));
      final query = DatabaseQuery(
        DatabaseCollection.mediaTickets,
        project: project.key,
        filters: [
          (
            field: DatabaseField.mediaState,
            comparison: DatabaseComparison.equal,
            value: state.name,
          ),
          if (state == MediaTicketState.staged)
            (
              field: DatabaseField.createdAt,
              comparison: DatabaseComparison.lessThan,
              value: aged,
            ),
        ],
        orderBy: const [(field: DatabaseField.createdAt, descending: true)],
        limit: 20,
      );
      DatabaseCursor? cursor;
      do {
        final page = await _database.query(query, after: cursor);
        if (!page.metadata.isServerConfirmed) return false;
        for (final ticket in page.records) {
          if (!await _tryCleanup(project.key, ticket.key.id)) confirmed = false;
        }
        cursor = page.nextCursor;
      } while (cursor != null);
    }
    return confirmed;
  });

  Future<bool> _tryCleanup(DocumentKey project, String id) async {
    try {
      final ticketRead = await _database.read(_ticketKey(project, id));
      if (!ticketRead.metadata.isServerConfirmed) return false;
      final document = ticketRead.value;
      if (document == null) return true;
      final ticket = MediaTicket.fromDocument(document);
      if (ticket.state == MediaTicketState.cleaned) return true;

      var revision = ticket.revision;
      if (ticket.state == MediaTicketState.staged) {
        final attached = await _database.read(_entryKey(project, ticket.slot));
        if (!attached.metadata.isServerConfirmed) return false;
        if (attached.value?.fields['mediaId'] == id) return true;
        // Firestore Rules recheck the reference during retirement so a
        // competing or ambiguously acknowledged save cannot lose an image.
        await _database.update(ticket.key, {
          'mediaState': MediaTicketState.retired.name,
        }, expectedRevision: revision++);
      }
      await _images.discardStagedImage(
        projectMediaPath(_scope.uid, project.id, id),
      );
      await _database.update(ticket.key, {
        'mediaState': MediaTicketState.cleaned.name,
      }, expectedRevision: revision);
      return true;
    } on DatabaseFailure {
      return false;
    } on ProjectMediaFailure {
      return false;
    }
  }

  ProjectMediaStore get _images =>
      _media ??
      (throw const ProjectMediaFailure(ProjectMediaIssue.unavailable));

  DocumentKey _entryKey(DocumentKey project, String slot) {
    final isCover = slot == 'cover';
    if (!isCover && !validDocumentationId(slot)) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    return DocumentKey.projectChild(
      project,
      isCover
          ? DatabaseCollection.projectCover
          : DatabaseCollection.progressLogs,
      slot,
    );
  }

  DocumentKey _ticketKey(DocumentKey project, String id) =>
      DocumentKey.projectChild(project, DatabaseCollection.mediaTickets, id);
}
