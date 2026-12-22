import 'dart:async';

import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/community/application/publication_providers.dart';
import 'package:dart_application/features/community/application/social_providers.dart';
import 'package:dart_application/features/community/data/firestore_social.dart';
import 'package:dart_application/features/community/domain/social.dart';
import 'package:dart_application/features/community/presentation/community_activity.dart';
import 'package:dart_application/features/community/presentation/moderation.dart';
import 'package:dart_application/features/community/presentation/social_controls.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'community_discovery_test.dart' show card;

final id = 'a' * 20;
final creator = 'b' * 64;
final target = (id: id, version: 1);
final item = {
  'id': 'e' * 64,
  'name': 'Aina Noor',
  'revision': 1,
  'mine': false,
  'body': 'Try old jars.',
};
final event = {
  'id': 'd' * 64,
  'name': 'Aina Noor',
  'read': false,
  'publicationId': id,
  'version': 1,
  'title': 'Garden',
  'kind': 'like',
};

class SocialFake extends Fake implements SocialRepository {
  bool liked = false,
      followed = false,
      mine = false,
      reviewer = false,
      fail = false;
  int reads = 0, likes = 0, reviews = 0;
  ReportReason? reason;
  final pending = Completer<void>();
  final changesStream = StreamController<int?>.broadcast();
  @override
  Stream<int?> changes(SocialTarget target) => changesStream.stream;
  @override
  Future<SocialState> summary(SocialTarget target) async {
    if (fail) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    return SocialState.fromMap({
      'likes': liked ? 1 : 0,
      'liked': liked,
      'likeRevision': likes,
      'comments': 1,
      'followers': followed ? 1 : 0,
      'mine': mine,
      'following': followed,
      'followRevision': 0,
    });
  }

  @override
  Future<void> like(SocialTarget target, bool enabled, int revision) async {
    likes++;
    await pending.future;
    liked = enabled;
  }

  @override
  Future<void> follow(SocialTarget target, int revision) async {
    followed = true;
  }

  @override
  Future<void> unfollow(String creatorId, int revision) async {
    followed = false;
  }

  @override
  Future<SocialPage<CommunityComment>> discussion(
    SocialTarget target,
    String? after,
  ) async {
    reads++;
    return SocialPage.fromMap({
      'rows': [
        {...item, 'mine': mine},
      ],
    }, CommunityComment.fromMap);
  }

  @override
  Future<SocialPage<CommunityEvent>> inbox(String? after) async =>
      SocialPage.fromMap({
        'rows': [event],
      }, CommunityEvent.fromMap);
  @override
  Future<bool> canReview() async => reviewer;
  @override
  Future<SocialPage<ReviewCase>> cases(bool history, String? after) async {
    reviews++;
    return SocialPage.fromMap({
      'rows': [
        {
          'id': creator,
          'reason': 'spam',
          'version': 1,
          'kind': 'comment',
          'eligible': false,
          'publicationId': id,
          'title': 'Garden',
          'body': 'Try old jars.',
        },
      ],
    }, ReviewCase.fromMap);
  }

  @override
  Future<void> report(
    SocialTarget target,
    CommunityComment? comment,
    ReportReason value,
  ) async {
    reason = value;
  }
}

Future<void> mount(
  WidgetTester tester,
  SocialFake api,
  Widget screen, {
  double width = 390,
  Stream<int?>? live,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 950);
  addTearDown(tester.view.reset);
  addTearDown(api.changesStream.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        socialRepositoryProvider.overrideWith((_) async => api),
        activeVersionProvider.overrideWith((_, _) => live ?? Stream.value(1)),
      ],
      child: MaterialApp(theme: AppTheme.light, home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test(
    'portfolio query is bounded, published-only and bound to one public identity',
    () {
      final q = portfolioQuery(creator);
      expect(q.limit, 12);
      expect(q.filters.map((v) => v.value), ['published', creator]);
      expect(q.sameShape(portfolioQuery('a' * 64)), isFalse);
      expect(
        () => portfolioQuery('private-user-id'),
        throwsA(isA<DatabaseFailure>()),
      );
    },
  );
  test(
    'malformed comments, oversized pages and malformed links are rejected',
    () {
      expect(
        () => CommunityComment.fromMap({...item, 'revision': 0}),
        throwsA(isA<DatabaseFailure>()),
      );
      expect(
        () => SocialPage.fromMap({
          'rows': List.filled(13, item),
        }, CommunityComment.fromMap),
        throwsA(isA<DatabaseFailure>()),
      );
      expect(
        () => CommunityEvent.fromMap({...event, 'publicationId': 'bad/id'}),
        throwsA(isA<DatabaseFailure>()),
      );
      expect(
        CommunityEvent.fromMap({'id': creator, 'read': true}).link,
        isNull,
      );
    },
  );
  for (final width in [360.0, 1120.0]) {
    testWidgets(
      'like waits for confirmation and suppresses duplicate taps at $width',
      (t) async {
        final api = SocialFake();
        await mount(
          t,
          api,
          Scaffold(body: SocialControls(card(id))),
          width: width,
        );
        await t.tap(find.text('Like (0)'));
        await t.pump();
        await t.tap(find.text('Like (0)'));
        await t.pump();
        expect(api.likes, 1);
        expect(find.text('Unlike (1)'), findsNothing);
        api.pending.complete();
        await t.pumpAndSettle();
        expect(find.text('Unlike (1)'), findsOneWidget);
        await t.tap(find.text('Unlike (1)'));
        await t.pumpAndSettle();
        expect(find.text('Like (0)'), findsOneWidget);
        await t.tap(find.text('Follow'));
        await t.pumpAndSettle();
        expect(find.text('Unfollow'), findsOneWidget);
        await t.tap(find.text('Unfollow'));
        await t.pumpAndSettle();
        expect(find.text('Follow'), findsOneWidget);
      },
    );
  }
  testWidgets('summary retry and self interaction restrictions', (t) async {
    final api = SocialFake()
      ..mine = true
      ..fail = true;
    await mount(
      t,
      api,
      Scaffold(body: SocialControls(card(id), reporting: true)),
    );
    api.fail = false;
    await t.tap(find.text('Retry interactions'));
    await t.pumpAndSettle();
    expect(find.text('Like (0)'), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
    expect(find.byTooltip('Report project'), findsNothing);
  });
  testWidgets(
    'foreign comment offers reporting only and needs an explicit reason',
    (t) async {
      final api = SocialFake();
      await mount(t, api, DiscussionScreen(target));
      expect(find.byTooltip('Edit comment'), findsNothing);
      expect(find.byTooltip('Delete comment'), findsNothing);
      await t.tap(find.byTooltip('Report comment'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Send report'),
            )
            .onPressed,
        isNull,
      );
      await t.tap(find.text('Spam'));
      await t.pump();
      await t.tap(find.text('Send report'));
      await t.pumpAndSettle();
      expect(api.reason, ReportReason.spam);
    },
  );
  testWidgets('author actions disappear on remote archive', (t) async {
    final api = SocialFake()..mine = true;
    final live = StreamController<int?>();
    addTearDown(live.close);
    live.add(1);
    await mount(t, api, DiscussionScreen(target), live: live.stream);
    expect(find.byTooltip('Edit comment'), findsOneWidget);
    expect(find.byTooltip('Delete comment'), findsOneWidget);
    expect(find.byTooltip('Report comment'), findsNothing);
    live.add(0);
    await t.pumpAndSettle();
    expect(find.text('Comments unavailable'), findsOneWidget);
    expect(find.text('Try old jars.'), findsNothing);
  });
  testWidgets('inbox conceals an archived target and actor', (t) async {
    await mount(
      t,
      SocialFake(),
      const CommunityActivity(),
      live: Stream.value(0),
    );
    expect(find.text('Activity unavailable'), findsOneWidget);
    expect(find.textContaining('Aina Noor'), findsNothing);
    expect(find.text('Garden'), findsNothing);
  });
  testWidgets('undesignated users do not query a review queue', (t) async {
    final api = SocialFake();
    await mount(t, api, const ReviewScreen());
    expect(find.text('Restricted access'), findsOneWidget);
    expect(api.reviews, 0);
  });
  testWidgets('a conflicted reviewer cannot act on the report', (t) async {
    final api = SocialFake()..reviewer = true;
    await mount(t, api, const ReviewScreen());
    expect(
      find.text('Another reviewer must decide this case.'),
      findsOneWidget,
    );
    expect(find.text('Remove comment'), findsNothing);
    expect(find.text('Dismiss report'), findsNothing);
  });
}
