import 'dart:async';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/education/application/education_providers.dart';
import 'package:dart_application/features/education/domain/assignment.dart';
import 'package:dart_application/features/education/domain/classroom.dart';
import 'package:dart_application/features/education/presentation/assignment_screen.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Reviews extends Fake implements EducationRepository {
  final stream = StreamController<EducationAccess?>();
  final now = DateTime.utc(2030);
  bool graded = false, approved = false, consented = false, denied = false;
  String? sent;
  PublicationDecision? decision;
  Receipt get receipt => (version: 1, projectRevision: 2, submittedAt: now);
  @override
  Stream<EducationAccess?> watchAccess() => stream.stream;
  void notify(int i) => stream.add((
    educator: true,
    learningCount: 1,
    recipient: '0123456789abcdef',
    sequence: i,
  ));
  @override
  Future<Assignment> assignment(AssignmentKey key) async {
    if (denied) throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    return Assignment(
      key: key,
      summary: AssignmentSummary(
        key.assignmentId,
        'Planter',
        AssignmentType.original,
        now,
        AssignmentStatus.published,
        2,
      ),
      className: 'Studio',
      open: true,
      archived: false,
      latestVersion: 1,
      submissionStatus: graded ? 'graded' : 'submitted',
      work: key.role == ClassRole.student
          ? (
              id: 'one~p',
              revision: 2,
              title: 'Tin pot',
              progress: 'completed',
              origin: 'original',
            )
          : null,
      brief: AssignmentBrief(
        title: 'Planter',
        type: AssignmentType.original,
        deadline: now,
        instructions: 'Reuse a tin',
        objectives: ['Reduce waste'],
        rubric: ['Stable base'],
        requirements: 'Explain',
      ),
    );
  }

  @override
  Future<ClassPage<SubmissionRow>> submissions(
    AssignmentKey key,
    String? after,
  ) async => (
    rows: [(id: 'member', name: 'Sam Lee', version: 1, status: 'submitted')],
    next: null,
  );
  @override
  Future<HistoryPage> history(
    AssignmentKey key,
    String? target,
    int? before,
  ) async => (rows: [receipt], next: null);
  @override
  Future<Snapshot> snapshot(
    AssignmentKey key,
    String? target,
    int version,
  ) async => (
    receipt: receipt,
    evidence: (
      title: 'Tin pot',
      description: 'A pot',
      progress: 'completed',
      origin: 'original',
      attribution: null,
      materials: ['Tin'],
      tools: <String>[],
      steps: ['Clean'],
    ),
    canAssess: !graded && target != null,
    permission: (
      eligible: graded,
      approved: approved,
      consented: consented,
      revision: 3,
    ),
    assessment: !graded
        ? null
        : (
            feedback: 'Great work',
            releasedAt: now,
            grade: (points: 4, maximum: 5),
            scores: [(points: 4, maximum: 5)],
          ),
  );
  @override
  Future<void> release(
    Assignment a,
    String target,
    Receipt r,
    String feedback,
    List<RubricScore>? scores,
  ) async {
    expect(target, 'member');
    expect(r, receipt);
    sent = feedback;
    graded = scores != null;
  }

  @override
  Future<void> decide(
    Assignment a,
    String? target,
    Snapshot saved,
    PublicationDecision action,
  ) async {
    expect(saved.permission.revision, 3);
    expect(saved.receipt, receipt);
    decision = action;
  }
}

void main() {
  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<_Reviews> open(
    WidgetTester t,
    ClassRole role, {
    bool graded = false,
    bool approved = false,
    bool consented = false,
  }) async {
    t.view.physicalSize = const Size(360, 820);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final repo = _Reviews()
      ..graded = graded
      ..approved = approved
      ..consented = consented
      ..notify(0);
    addTearDown(repo.stream.close);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          isolatedEducationProvider.overrideWithValue(true),
          activeSessionProvider.overrideWithValue(AppSession(accountId: 'one')),
          educationRepositoryProvider.overrideWith((ref) async => repo),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Consumer(
            builder: (context, ref, child) =>
                ref.watch(educationAccessProvider).asData?.value == null
                ? const SizedBox.shrink()
                : child!,
            child: AssignmentScreen(
              room: (id: 'room', role: role),
              assignmentId: 'a',
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pumpAndSettle();
    if (role == ClassRole.educator) await tap(t, 'Sam Lee');
    await tap(t, 'View version 1');
    return repo;
  }

  testWidgets(
    'missing feedback and invalid points block release, request sends feedback only',
    (t) async {
      final repo = await open(t, ClassRole.educator);
      await tap(t, 'Review grade');
      expect(find.textContaining('Add feedback'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(2), 'Fix base');
      await t.enterText(find.byType(TextField).at(0), '6');
      await t.enterText(find.byType(TextField).at(1), '5');
      await tap(t, 'Review grade');
      expect(find.textContaining('Enter whole numbers'), findsOneWidget);
      await tap(t, 'Request revision');
      await tap(t, 'Send request');
      expect(repo.sent, 'Fix base');
      expect(repo.graded, false);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'reviewed teacher view separates explicit approval from grade release',
    (t) async {
      final repo = await open(t, ClassRole.educator, graded: true);
      expect(find.text('Allow sharing'), findsNothing);
      expect(find.text('Review grade'), findsNothing);
      await tap(t, 'Approve sharing');
      await tap(t, 'Confirm decision');
      expect(repo.decision, PublicationDecision.approvePublication);
    },
  );
  testWidgets(
    'student sees only released result and cannot grant educator approval',
    (t) async {
      final repo = await open(t, ClassRole.student, graded: true);
      expect(find.text('Grade · 4 / 5'), findsOneWidget);
      expect(find.text('Stable base · 4 / 5'), findsOneWidget);
      expect(find.text('Great work'), findsOneWidget);
      for (final label in [
        'Review grade',
        'Request revision',
        'Approve sharing',
        'Allow sharing',
      ]) {
        expect(find.text(label), findsNothing);
      }
      repo.denied = true;
      repo.notify(1);
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('Great work'), findsNothing);
      expect(find.text('Record unavailable'), findsOneWidget);
    },
  );
  testWidgets(
    'student consent requires confirmation and supports cancellation',
    (t) async {
      final repo = await open(
        t,
        ClassRole.student,
        graded: true,
        approved: true,
      );
      await tap(t, 'Allow sharing');
      await tap(t, 'Cancel');
      expect(repo.decision, isNull);
      await tap(t, 'Allow sharing');
      await tap(t, 'Confirm decision');
      expect(repo.decision, PublicationDecision.consentPublication);
    },
  );
  testWidgets('student can withdraw a previous consent at narrow width', (
    t,
  ) async {
    final repo = await open(
      t,
      ClassRole.student,
      graded: true,
      approved: true,
      consented: true,
    );
    await tap(t, 'Withdraw consent');
    await tap(t, 'Confirm decision');
    expect(repo.decision, PublicationDecision.withdrawConsent);
    expect(t.takeException(), isNull);
  });
}
