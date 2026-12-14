import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';

final _privateId = RegExp(r'^[A-Za-z0-9_-]{24}$');
final _blankNote = RegExp(r'^[\s\p{Z}\u000B\u0085\uFEFF]*$', unicode: true);

bool validDocumentationId(String value) =>
    _privateId.stringMatch(value) == value;

bool validProgressNote(String note, {required bool hasImage}) =>
    note.runes.length <= 2000 && (hasImage || !_blankNote.hasMatch(note));

final class ProjectDocumentation {
  const ProjectDocumentation({
    required this.key,
    required this.note,
    required this.mediaId,
    required this.revision,
    required this.metadata,
  });

  factory ProjectDocumentation.fromDocument(DatabaseDocument document) {
    final fields = document.fields;
    final isCover = document.key.collection == DatabaseCollection.projectCover;
    final note = isCover
        ? ''
        : databaseString(fields, 'note', allowBlank: true);
    final mediaId = databaseString(fields, 'mediaId', allowBlank: true);
    final revision = fields['revision'];
    if ((mediaId.isNotEmpty && !validDocumentationId(mediaId)) ||
        (isCover && mediaId.isEmpty) ||
        !validProgressNote(note, hasImage: mediaId.isNotEmpty) ||
        revision is! int ||
        revision < 1) {
      malformedDatabaseRecord();
    }
    return ProjectDocumentation(
      key: document.key,
      note: note,
      mediaId: mediaId.isEmpty ? null : mediaId,
      revision: revision,
      metadata: RecordMetadata.fromMap(
        fields,
        hasPendingWrites: document.metadata.hasPendingWrites,
      ),
    );
  }

  final DocumentKey key;
  final String note;
  final String? mediaId;
  final int revision;
  final RecordMetadata metadata;
  bool get isCover => key.collection == DatabaseCollection.projectCover;
}

enum MediaTicketState { staged, retired, cleaned }

final class MediaTicket {
  const MediaTicket(this.key, this.slot, this.state, this.revision);

  factory MediaTicket.fromDocument(DatabaseDocument document) {
    final slot = databaseString(document.fields, 'slot');
    final revision = document.fields['revision'];
    if ((slot != 'cover' && !validDocumentationId(slot)) ||
        revision is! int ||
        revision < 1) {
      malformedDatabaseRecord();
    }
    return MediaTicket(
      document.key,
      slot,
      databaseEnum(document.fields, 'mediaState', {
        for (final state in MediaTicketState.values) state.name: state,
      }),
      revision,
    );
  }

  final DocumentKey key;
  final String slot;
  final MediaTicketState state;
  final int revision;
}
