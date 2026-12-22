import 'dart:async';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/education/application/education_providers.dart';
import 'package:dart_application/features/education/domain/assignment.dart';
import 'package:dart_application/features/education/domain/classroom.dart';
import 'package:dart_application/features/education/presentation/assignment_form.dart';
import 'package:dart_application/features/education/presentation/assignment_screen.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const id = 'a1234567890123456789';
const room = 'c1234567890123456789';
final deadline = DateTime.utc(2038, 10, 11, 12, 30);
final brief = AssignmentBrief(
  title: 'Tin planter',
  type: AssignmentType.open,
  deadline: deadline,
  instructions: 'Use an empty tin.',
  objectives: ['Reuse metal'],
  rubric: ['Stable base'],
  requirements: 'Describe the process.',
);

class _Repo extends Fake implements EducationRepository {
  final stream = StreamController<EducationAccess?>();
  final ready = Completer<void>();
  bool denied = false;
  bool empty = false;
  int reads = 0;
  AssignmentStatus status = AssignmentStatus.published;
  AssignmentSummary get summary =>
      AssignmentSummary(id, brief.title, brief.type, deadline, status, 1);
  @override
  Stream<EducationAccess?> watchAccess() => stream.stream;
  void notify(int i) => stream.add((
    educator: true,
    learningCount: 1,
    recipient: '0123456789abcdef',
    sequence: i,
  ));
  @override
  Future<AssignmentPage> assignments(
    String id,
    ClassRole role,
    String? after,
  ) async {
    await ready.future;
    if (denied) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    return (
      name: 'Studio',
      archived: false,
      rows: empty ? <AssignmentSummary>[] : [summary],
      next: null,
    );
  }

  @override
  Future<Assignment> assignment(AssignmentKey key) async {
    reads++;
    if (denied) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    return Assignment(
      key: key,
      brief: brief,
      summary: summary,
      className: 'Studio',
      archived: false,
      open: status == AssignmentStatus.published,
      work: key.role == ClassRole.student
          ? (
              id: 'one~p',
              title: 'My working copy',
              origin: 'original',
              revision: 2,
              progress: 'in_progress',
            )
          : null,
    );
  }

  @override
  Future<ClassPage<SubmissionRow>> submissions(
    AssignmentKey key,
    String? after,
  ) async => (rows: <SubmissionRow>[], next: null);
  @override
  Future<Preview> previewSubmission(Assignment a) async => (
    version: 1,
    projectRevision: 2,
    digest: 'test',
    evidence: (
      title: 'My preview',
      description: 'A pot',
      progress: 'in_progress',
      origin: 'original',
      attribution: null,
      materials: ['Tin'],
      tools: <String>[],
      steps: ['Prepare tin'],
    ),
  );
}

void main() {
  test(
    'strict UTC deadlines reject calendar overflow, locale and partial values',
    () {
      expect(parseDeadline(utcMinute(deadline)), deadline);
      for (final d in [
        '2031-02-29 14:00',
        '2030-11-31 12:00',
        '2030-04-30 24:00',
        '01/02/2030',
        '2030-11-11',
      ]) {
        expect(parseDeadline(d), isNull);
      }
    },
  );
  test(
    'brief serialization preserves requirements and has no author or assessment keys',
    () {
      final map = brief.toMap();
      expect(map['submissionRequirements'], {
        'instructions': 'Describe the process.',
      });
      expect(map['deadline'], deadline.millisecondsSinceEpoch);
      expect(map.keys.toSet(), {
        'title',
        'type',
        'instructions',
        'objectives',
        'rubric',
        'submissionRequirements',
        'deadline',
      });
    },
  );
  test(
    'typed summaries deny unknown types, path segments and malformed revisions',
    () {
      final row = {
        ...brief.toMap(),
        'id': id,
        'status': 'published',
        'revision': 1,
      };
      expect(AssignmentSummary.parse(row).type, AssignmentType.open);
      for (final bad in [
        {'id': '../x'},
        {'type': 'grade'},
        {'status': 'deleted'},
        {'revision': 0},
        {'deadline': -1},
      ]) {
        expect(
          () => AssignmentSummary.parse({...row, ...bad}),
          throwsA(isA<DatabaseFailure>()),
        );
      }
    },
  );
  testWidgets('empty brief and invalid rubric are blocked before save', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AssignmentForm(
              initial: null,
              busy: false,
              save: (_) => fail('invalid brief'),
              cancel: () {},
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(4), 'One\nOne');
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(find.text('Enter title.'), findsOneWidget);
    expect(find.textContaining('distinct'), findsOneWidget);
  });
  Future<_Repo> mount(
    WidgetTester tester,
    ClassRole role, {
    bool list = false,
    AssignmentStatus status = AssignmentStatus.published,
  }) async {
    tester.view.physicalSize = const Size(360, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = _Repo()
      ..status = status
      ..notify(0);
    addTearDown(repo.stream.close);
    await tester.pumpWidget(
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
              room: (id: room, role: role),
              assignmentId: list ? null : id,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    if (!list) await tester.pumpAndSettle();
    return repo;
  }

  testWidgets(
    'list renders loading, empty, failure and recovered states at phone width',
    (tester) async {
      final repo = await mount(tester, ClassRole.student, list: true);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repo.empty = true;
      repo.ready.complete();
      await tester.pumpAndSettle();
      expect(find.text('No assignments yet'), findsOneWidget);
      expect(find.text('Create assignment'), findsNothing);
      repo.denied = true;
      repo.notify(1);
      await tester.pumpAndSettle();
      expect(find.text('Record unavailable'), findsOneWidget);
      repo.denied = false;
      repo.empty = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Tin planter'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'published teacher view has a queue but no grading or private work controls',
    (tester) async {
      await mount(tester, ClassRole.educator);
      expect(find.text('Close assignment'), findsOneWidget);
      expect(find.text('No submissions yet.'), findsOneWidget);
      expect(find.text('Open private project'), findsNothing);
      expect(find.text('Grade'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('draft author can edit and publish without submission access', (
    tester,
  ) async {
    await mount(tester, ClassRole.educator, status: AssignmentStatus.draft);
    expect(find.text('Edit draft'), findsOneWidget);
    expect(find.text('Publish assignment'), findsOneWidget);
    expect(find.text('Submissions'), findsNothing);
  });
  testWidgets(
    'revoked student loses preview and details with another active class',
    (tester) async {
      final repo = await mount(tester, ClassRole.student);
      expect(find.text('Close assignment'), findsNothing);
      await tester.ensureVisible(find.text('Preview submission'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preview submission'));
      await tester.pumpAndSettle();
      expect(find.text('My preview'), findsOneWidget);
      repo.denied = true;
      repo.notify(1);
      await tester.pumpAndSettle();
      expect(find.text('My preview'), findsNothing);
      expect(find.text('Tin planter'), findsNothing);
      expect(find.text('Record unavailable'), findsOneWidget);
      expect(repo.reads, 2);
    },
  );
  testWidgets(
    'closed student assignment retains work and suppresses submission',
    (tester) async {
      await mount(tester, ClassRole.student, status: AssignmentStatus.closed);
      expect(find.text('Open private project'), findsOneWidget);
      expect(find.text('Preview submission'), findsNothing);
      expect(find.textContaining('UTC'), findsOneWidget);
    },
  );
}
