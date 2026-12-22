import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';
import '../../notifications/domain/preferences.dart';
import 'publication.dart';

typedef SocialTarget = ({String id, int version});
typedef RowData = Map<String, Object?>;

extension PublicationTarget on Publication {
  SocialTarget get target => (id: id, version: version);
}

int checkedNumber(RowData data, String field, {int min = 0}) {
  final n = data[field];
  if (n is! int || n < min) malformedDatabaseRecord();
  return n;
}

String checkedId(RowData data, String field) {
  final value = databaseString(data, field);
  if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(value)) malformedDatabaseRecord();
  return value;
}

bool checkedFlag(RowData data, String field) =>
    data[field] is bool ? data[field]! as bool : malformedDatabaseRecord();

class SocialState {
  SocialState.fromMap(RowData data)
    : likes = checkedNumber(data, 'likes'),
      comments = checkedNumber(data, 'comments'),
      followers = checkedNumber(data, 'followers'),
      mine = checkedFlag(data, 'mine'),
      liked = checkedFlag(data, 'liked'),
      following = checkedFlag(data, 'following'),
      likeRevision = checkedNumber(data, 'likeRevision'),
      followRevision = checkedNumber(data, 'followRevision');
  final int likes, comments, followers, likeRevision, followRevision;
  final bool liked, following, mine;
}

class CommunityComment {
  CommunityComment.fromMap(RowData data)
    : id = checkedId(data, 'id'),
      name = databaseString(data, 'name'),
      body = databaseString(data, 'body'),
      mine = checkedFlag(data, 'mine'),
      revision = checkedNumber(data, 'revision', min: 1);
  final String id, name, body;
  final bool mine;
  final int revision;
}

class SocialPage<T> {
  SocialPage.fromMap(RowData data, T Function(RowData) decode)
    : next = data['next'] == null ? null : checkedId(data, 'next') {
    final items = data['rows'];
    if (items is! List || items.length > 12) malformedDatabaseRecord();
    rows = List.unmodifiable(
      items.map(
        (row) => row is RowData ? decode(row) : malformedDatabaseRecord(),
      ),
    );
  }
  final String? next;
  late final List<T> rows;
}

class ActivityLink {
  ActivityLink.fromMap(RowData data)
    : title = databaseString(data, 'title'),
      name = databaseString(data, 'name'),
      target = (
        id: databaseString(data, 'publicationId'),
        version: checkedNumber(data, 'version', min: 1),
      ) {
    if (!RegExp(r'^[a-zA-Z0-9]{20}$').hasMatch(target.id)) {
      malformedDatabaseRecord();
    }
  }
  final String title, name;
  final SocialTarget target;
}

enum EventKind { like, comment, follow }

class CommunityEvent {
  CommunityEvent.fromMap(RowData data)
    : id = checkedId(data, 'id'),
      read = checkedFlag(data, 'read'),
      link = data['publicationId'] == null ? null : ActivityLink.fromMap(data),
      kind = data['publicationId'] == null
          ? null
          : databaseEnum(data, 'kind', {
              for (final k in EventKind.values) k.name: k,
            });
  final String id;
  final bool read;
  final ActivityLink? link;
  final EventKind? kind;
}

class FollowedCreator {
  FollowedCreator.fromMap(RowData data)
    : id = checkedId(data, 'creatorId'),
      revision = checkedNumber(data, 'revision', min: 1),
      latest = data['publicationId'] == null
          ? null
          : ActivityLink.fromMap(data);
  final String id;
  final int revision;
  final ActivityLink? latest;
}

enum ReportReason {
  spam('Spam'),
  unsafe('Unsafe instructions'),
  abuse('Harassment or abuse'),
  rights('Copyright or ownership'),
  privacy('Personal information');

  const ReportReason(this.label);
  final String label;
}

class ReviewCase {
  ReviewCase.fromMap(RowData data)
    : id = checkedId(data, 'id'),
      version = checkedNumber(data, 'version', min: 1),
      reason = databaseEnum(data, 'reason', {
        for (final r in ReportReason.values) r.name: r,
      }),
      kind = databaseEnum(data, 'kind', const {
        'comment': 'Comment',
        'publication': 'Publication',
      }),
      outcome = data['outcome'] as String?,
      note = data['note'] as String?,
      decidedAt = data['decidedAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              checkedNumber(data, 'decidedAt'),
            ),
      eligible = data['eligible'] == true,
      title = data['title'] as String?,
      body = data['body'] as String?,
      publicationId = data['publicationId'] as String?;
  final String id, kind;
  final ReportReason reason;
  final int version;
  final bool eligible;
  final String? publicationId, title, body, outcome, note;
  final DateTime? decidedAt;
}

abstract interface class SocialRepository {
  Future<NotificationPreferences> preferences();
  Future<void> savePreferences(NotificationPreferences value);
  Future<bool> canReview();
  Future<void> report(
    SocialTarget target,
    CommunityComment? comment,
    ReportReason reason,
  );
  Future<SocialPage<ReviewCase>> cases(bool history, String? after);
  Future<void> decide(String reportId, bool remove, String note);
  Stream<int?> changes(SocialTarget target);
  Future<SocialState> summary(SocialTarget target);
  Future<SocialPage<CommunityComment>> discussion(
    SocialTarget target,
    String? after,
  );
  Future<DatabasePage<Publication>> portfolio(
    String creatorId,
    DatabaseCursor? after,
  );
  Future<SocialPage<CommunityEvent>> inbox(String? after);
  Future<SocialPage<FollowedCreator>> following(String? after);
  Future<void> like(SocialTarget target, bool enabled, int revision);
  Future<void> follow(SocialTarget target, int revision);
  Future<void> unfollow(String creatorId, int revision);
  Future<void> post(SocialTarget target, String body);
  Future<void> edit(SocialTarget target, CommunityComment comment, String body);
  Future<void> remove(SocialTarget target, CommunityComment comment);
  Future<void> markRead(String id);
}
