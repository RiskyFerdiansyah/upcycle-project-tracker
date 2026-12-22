import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/trusted_callable.dart';
import '../../notifications/domain/preferences.dart';
import '../../projects/domain/project_repository.dart';
import '../domain/publication.dart';
import '../domain/social.dart';

DatabaseQuery portfolioQuery(String creatorId) => DatabaseQuery(
  DatabaseCollection.publications,
  limit: 12,
  filters: [
    (
      field: DatabaseField.status,
      comparison: DatabaseComparison.equal,
      value: 'published',
    ),
    (
      field: DatabaseField.creatorId,
      comparison: DatabaseComparison.equal,
      value: creatorId,
    ),
  ],
  orderBy: const [(field: DatabaseField.publishedAt, descending: true)],
);

final class FirestoreSocial implements SocialRepository {
  FirestoreSocial(this._helper, this._scope, this._call);
  final DatabaseHelper _helper;
  final DatabaseAccountScope _scope;
  final TrustedCallable _call;

  @override
  Stream<int?> changes(SocialTarget target) => (_helper as InteractionMonitor)
      .interactionSequence(target.id, target.version)
      .asyncMap((n) => _scope.run(() async => n));

  Future<RowData> _read(String operation, RowData fields) => _scope.run(
    () => _call.run(uid: _scope.uid, operation: operation, fields: fields),
  );

  Future<void> _write(String operation, RowData fields) async {
    final payload = {...fields, 'requestId': newProjectRequestId()};
    try {
      await _read(operation, payload);
    } on DatabaseFailure catch (e) {
      if (e.issue != DatabaseIssue.unavailable) rethrow;
      // A lost response may have followed a successful commit.
      await _read(operation, payload);
    }
  }

  RowData _target(SocialTarget target) => {
    'publicationId': target.id,
    'version': target.version,
  };
  RowData _comment(CommunityComment comment) => {
    'commentId': comment.id,
    'revision': comment.revision,
  };

  @override
  Future<SocialState> summary(SocialTarget target) async =>
      SocialState.fromMap(await _read('socialState', _target(target)));
  @override
  Future<SocialPage<CommunityComment>> discussion(
    SocialTarget target,
    String? after,
  ) async => SocialPage.fromMap(
    await _read('discussion', {..._target(target), 'after': after}),
    CommunityComment.fromMap,
  );
  @override
  Future<DatabasePage<Publication>> portfolio(
    String creatorId,
    DatabaseCursor? after,
  ) => _scope.run(() async {
    final result = await _helper.query(portfolioQuery(creatorId), after: after);
    if (!result.metadata.isServerConfirmed) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    return result.map((doc) {
      if (doc.key.collection != DatabaseCollection.publications ||
          !doc.metadata.isServerConfirmed ||
          doc.fields['creatorId'] != creatorId ||
          doc.fields['publishedAt'] is! DateTime) {
        malformedDatabaseRecord();
      }
      return Publication.fromMap(doc.key.id, doc.fields);
    });
  });
  @override
  Future<NotificationPreferences> preferences() async =>
      NotificationPreferences.parse(await _read('notificationPreferences', {}));

  @override
  Future<void> savePreferences(NotificationPreferences value) =>
      _write('saveNotificationPreferences', value.toMap());

  @override
  Future<SocialPage<CommunityEvent>> inbox(String? after) async =>
      SocialPage.fromMap(
        await _read('inbox', {'after': after}),
        CommunityEvent.fromMap,
      );
  @override
  Future<SocialPage<FollowedCreator>> following(String? after) async =>
      SocialPage.fromMap(
        await _read('following', {'after': after}),
        FollowedCreator.fromMap,
      );

  @override
  Future<void> like(SocialTarget target, bool enabled, int revision) => _write(
    'setLike',
    {..._target(target), 'enabled': enabled, 'revision': revision},
  );
  @override
  Future<void> follow(SocialTarget target, int revision) =>
      _write('followCreator', {..._target(target), 'revision': revision});
  @override
  Future<void> unfollow(String creatorId, int revision) =>
      _write('unfollowCreator', {'creatorId': creatorId, 'revision': revision});
  @override
  Future<void> post(SocialTarget target, String body) =>
      _write('postComment', {..._target(target), 'body': body});
  @override
  Future<void> edit(
    SocialTarget target,
    CommunityComment comment,
    String body,
  ) => _write('editComment', {
    ..._target(target),
    ..._comment(comment),
    'body': body,
  });
  @override
  Future<void> remove(SocialTarget target, CommunityComment comment) =>
      _write('deleteComment', {..._target(target), ..._comment(comment)});
  @override
  Future<bool> canReview() async =>
      checkedFlag(await _read('reviewerAccess', {}), 'allowed');
  @override
  Future<void> report(
    SocialTarget target,
    CommunityComment? comment,
    ReportReason reason,
  ) => _write('reportContent', {
    ..._target(target),
    'commentId': comment?.id,
    'revision': comment?.revision ?? 0,
    'reason': reason.name,
  });
  @override
  Future<SocialPage<ReviewCase>> cases(bool history, String? after) async =>
      SocialPage.fromMap(
        await _read(history ? 'reviewHistory' : 'reviewQueue', {
          'after': after,
        }),
        ReviewCase.fromMap,
      );
  @override
  Future<void> decide(String reportId, bool remove, String note) =>
      _write('decideReport', {
        'reportId': reportId,
        'outcome': remove ? 'remove' : 'dismiss',
        'note': note,
      });
  @override
  Future<void> markRead(String id) =>
      _write('markRead', {'notificationId': id});
}
