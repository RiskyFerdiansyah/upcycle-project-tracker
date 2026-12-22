import 'dart:async';

import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/education/application/education_providers.dart';
import 'package:dart_application/features/education/domain/classroom.dart';
import 'package:dart_application/features/education/domain/learning.dart';
import 'package:dart_application/features/education/presentation/activity_screen.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repo extends Fake implements EducationRepository {
  final stream = StreamController<EducationAccess?>();
  bool revoked = false,
      archived = false,
      downloaded = false,
      graded = false,
      empty = false;
  final now = DateTime.utc(2026, 12, 21);
  int views = 0;
  void notify(int n) => stream.add((
    educator: true,
    learningCount: 1,
    sequence: n,
    recipient: '0123456789abcdef',
  ));
  @override
  Stream<EducationAccess?> watchAccess() => stream.stream;
  @override
  Future<Classroom> detail(String id, ClassRole role) async {
    if (revoked) throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    return Classroom(
      id,
      role,
      const ClassFields('Garden', 'Class', 'Studio', 'Spring', 'garden'),
      1,
      archived,
      null,
      false,
    );
  }

  static const item = (id: 'one', revision: 1);
  @override
  Future<ClassPage<LearningItem>> activities(
    LearningScope room,
    ActivityKind kind,
    String? after,
  ) async => (
    rows: empty
        ? <LearningItem>[]
        : [
            LearningItem(
              item,
              'Tin lesson',
              kind == ActivityKind.discussion ? 'locked' : 'published',
              bytes: 20,
              description: 'Instructions',
              mark: (status: 'present', revision: 1),
              opened: now,
              author: 'Sam',
            ),
          ],
    next: null,
  );
  @override
  Future<String> resourceText(
    LearningScope room,
    ItemKey key, {
    String? transfer,
  }) async {
    downloaded = transfer != null;
    return 'Care for your tin';
  }

  @override
  Future<Topic> thread(LearningScope room, String id, String? after) async => (
    key: item,
    title: 'Watering',
    name: 'Sam',
    body: 'Weekly?',
    mine: false,
    status: 'locked',
    replies: (
      rows: <Reply>[(id: 'r', body: 'Reply removed', name: null, mine: false)],
      next: null,
    ),
  );
  @override
  Future<PersonalProgress> personalProgress(LearningScope room) async => (
    since: now,
    counts: {
      for (final k in LearningSignal.values)
        k: k == LearningSignal.login ? null : 0,
    },
  );
  @override
  Future<Quiz> quiz(LearningScope room, String id, String? after) async => (
    key: item,
    title: 'Tin check',
    instructions: 'Choose one',
    count: 2,
    maximum: 2,
    status: 'published',
    questions: [
      for (final prompt in ['Wash?', 'Plant?'])
        (prompt: prompt, options: ['Yes', 'No'], correct: null, points: 1),
    ],
    attempt: (
      name: null,
      revision: 1,
      status: graded ? 'completed' : 'started',
      started: now,
      completed: graded ? now : null,
      answers: <int?>[null, null],
      score: graded ? 2 : null,
    ),
    results: (rows: <QuizAttempt>[], next: null),
  );
  @override
  Future<void> quizAction(
    LearningScope room,
    Quiz quiz,
    QuizAction action, {
    List<int?>? answers,
  }) async {
    expect(action, QuizAction.finishQuiz);
    expect(answers, [0, 1]);
    graded = true;
  }
}

void main() {
  Future<_Repo> open(
    WidgetTester t,
    ActivityKind kind, {
    bool teacher = false,
    bool archived = false,
    bool empty = false,
  }) async {
    t.view.physicalSize = const Size(350, 840);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final r = _Repo()
      ..archived = archived
      ..empty = empty
      ..notify(0);
    addTearDown(r.stream.close);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          isolatedEducationProvider.overrideWithValue(true),
          activeSessionProvider.overrideWithValue(AppSession(accountId: 'one')),
          educationRepositoryProvider.overrideWith((ref) async => r),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Consumer(
            builder: (context, ref, child) =>
                ref.watch(educationAccessProvider).asData?.value == null
                ? const SizedBox.shrink()
                : child!,
            child: ActivityScreen((
              id: 'room',
              role: teacher ? ClassRole.educator : ClassRole.student,
            ), kind),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pumpAndSettle();
    return r;
  }

  Future<void> press(WidgetTester t, String text) async {
    final f = find.text(text);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'resource preview is separate from receipt, access loss clears content',
    (t) async {
      final repo = await open(t, ActivityKind.resources);
      expect(find.text('New resource'), findsNothing);
      await press(t, 'Preview');
      expect(repo.downloaded, false);
      await press(t, 'Back to list');
      await press(t, 'Download');
      expect(repo.downloaded, true);
      expect(find.text('Care for your tin'), findsOneWidget);
      repo.revoked = true;
      repo.notify(1);
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('Care for your tin'), findsNothing);
      expect(find.text('Record unavailable'), findsOneWidget);
    },
  );
  testWidgets('blank class resource cannot publish, empty state is visible', (
    t,
  ) async {
    await open(t, ActivityKind.resources, teacher: true, empty: true);
    expect(find.text('Nothing on this page'), findsOneWidget);
    await press(t, 'New resource');
    await press(t, 'Publish resource');
    expect(find.textContaining('Fill in all fields'), findsOneWidget);
  });
  testWidgets('students see only their attendance and no roster', (t) async {
    await open(t, ActivityKind.attendance);
    expect(find.text('My attendance · present'), findsOneWidget);
    expect(find.text('View roster'), findsNothing);
    expect(find.text('New session'), findsNothing);
  });
  testWidgets(
    'locked discussion and moderated reply render without student controls',
    (t) async {
      await open(t, ActivityKind.discussion);
      await press(t, 'Open discussion');
      expect(find.text('Reply removed'), findsOneWidget);
      expect(find.text('Post reply'), findsNothing);
      expect(find.text('Remove discussion'), findsNothing);
    },
  );
  testWidgets(
    'quiz navigation, required answers, cancellation and explicit submission',
    (t) async {
      final repo = await open(t, ActivityKind.quizzes);
      await press(t, 'Tin lesson');
      expect(find.text('New quiz'), findsNothing);
      expect(find.text('Answer every question to submit.'), findsOneWidget);
      await press(t, 'Yes');
      await press(t, 'Next question');
      await press(t, 'No');
      await press(t, 'Submit quiz');
      await press(t, 'Cancel');
      expect(repo.graded, false);
      await press(t, 'Submit quiz');
      await press(t, 'Confirm');
      expect(repo.graded, true);
      expect(find.textContaining('Score · 2 / 2'), findsOneWidget);
    },
  );
  testWidgets('archived quiz has no attempt or draft controls', (t) async {
    await open(t, ActivityKind.quizzes, archived: true);
    await press(t, 'Tin lesson');
    expect(find.text('Closed · Incomplete attempt'), findsOneWidget);
    expect(find.text('Save answers'), findsNothing);
  });
  testWidgets(
    'personal progress distinguishes unavailable logins and observed zero',
    (t) async {
      await open(t, ActivityKind.progress);
      expect(find.text('Unavailable'), findsOneWidget);
      expect(find.text('No quiz attempts recorded'), findsOneWidget);
      expect(find.text('0'), findsWidgets);
      expect(find.text('Prediction'), findsNothing);
    },
  );
}
