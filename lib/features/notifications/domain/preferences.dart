import '../../../core/database/database_record.dart';

enum NoticeOption { like, comment, follow, submission, review, showDetails }

final class NotificationPreferences {
  NotificationPreferences(this.revision, Set<NoticeOption> enabled)
    : enabled = Set.unmodifiable(enabled);

  final int revision;
  final Set<NoticeOption> enabled;

  factory NotificationPreferences.parse(Map<String, Object?> data) {
    final revision = data['revision'];
    if (revision is! int ||
        revision < 0 ||
        data.length != NoticeOption.values.length + 1 ||
        NoticeOption.values.any((option) => data[option.name] is! bool)) {
      malformedDatabaseRecord();
    }
    return NotificationPreferences(revision, {
      for (final option in NoticeOption.values)
        if (data[option.name] == true) option,
    });
  }

  Map<String, Object?> toMap() => {
    'revision': revision,
    for (final option in NoticeOption.values)
      option.name: enabled.contains(option),
  };
}
