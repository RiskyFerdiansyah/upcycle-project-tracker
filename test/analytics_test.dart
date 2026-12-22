import 'dart:async';

import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/education/application/education_providers.dart';
import 'package:dart_application/features/education/domain/analytics.dart';
import 'package:dart_application/features/education/domain/classroom.dart';
import 'package:dart_application/features/education/presentation/analytics_screen.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const room = '12345678901234567890';
const member = '12345678901234567891';
const query = (id: room, memberId: null, cursor: null);
final time = DateTime.utc(2026, 12, 22);
Map<String, Object?> row(String id, String name, {bool gap = false}) => {
  'memberId': id,
  'name': name,
  'start': [100, 0],
  'counts': {for (final k in signals.keys) k: gap ? null : 0},
  'coverage': {
    for (final k in signals.keys) k: gap ? 'uncovered_window' : 'covered',
  },
};
Map<String, Object?> data() => {
  'classId': room,
  'name': 'Garden studio',
  'cutoff': [150, 0],
  'featureSchemaVersion': 'upcycle.descriptive.v1',
  'size': 2,
  'rows': [
    row(member, 'Sam Lee'),
    row('12345678901234567892', 'Tess', gap: true),
  ],
};

class _Repo extends Fake implements EducationRepository {
  final access = StreamController<EducationAccess?>();
  bool fail = false, empty = false;
  Completer<void>? wait;
  int requests = 0;
  Availability result = Availability.incompatible;
  void notify(bool enabled) => access.add((
    educator: enabled,
    learningCount: 1,
    sequence: requests,
    recipient: '0123456789abcdef',
  ));
  @override
  Stream<EducationAccess?> watchAccess() => access.stream;
  @override
  Future<AnalyticsReport> analytics(AnalyticsQuery q) async {
    requests++;
    await wait?.future;
    if (fail) throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    if (empty) return AnalyticsReport('Empty class', time, 0, []);
    final overview = AnalyticsReport.parse(data(), query);
    if (q.memberId == null) return overview;
    final person = overview.learners.firstWhere((r) => r.id == q.memberId);
    return AnalyticsReport(
      overview.name,
      overview.end,
      1,
      [person],
      current: person.complete ? result : Availability.insufficient,
    );
  }
}

Future<_Repo> _open(
  WidgetTester t, {
  bool educator = true,
  bool loading = false,
  bool empty = false,
  double width = 360,
  double scale = 1,
}) async {
  final repo = _Repo()..empty = empty;
  if (loading) repo.wait = Completer<void>();
  repo.notify(educator);
  t.view.physicalSize = Size(width, 1000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(repo.access.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        isolatedEducationProvider.overrideWithValue(true),
        activeSessionProvider.overrideWithValue(
          AppSession(accountId: 'teacher'),
        ),
        educationRepositoryProvider.overrideWith((ref) async => repo),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Consumer(
          builder: (context, ref, child) =>
              ref.watch(educationAccessProvider).asData?.value == null
              ? const SizedBox.shrink()
              : MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
          child: const AnalyticsScreen(room),
        ),
      ),
    ),
  );
  await t.pump();
  if (!loading) await t.pumpAndSettle();
  return repo;
}

Future<void> press(WidgetTester t, String label) async {
  final f = find.text(label);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('covered zeros, nulls, denominators, scope and contract validation', () {
    final report = AnalyticsReport.parse(data(), query);
    expect(report.complete, 1);
    expect(report.total('class_view'), 0);
    expect(report.covered('class_view'), 1);
    final gap = AnalyticsReport.parse({
      ...data(),
      'size': 1,
      'rows': [row(member, 'Tess', gap: true)],
    }, query);
    expect(gap.total('class_view'), isNull);
    expect(gap.covered('class_view'), 0);
    for (final change in [
      {'size': 3},
      {'classId': member},
      {'featureSchemaVersion': 'unknown'},
      {'label': null},
      {
        'rows': [row(member, 'Sam'), row(member, 'Sam')],
      },
    ]) {
      expect(
        () => AnalyticsReport.parse({...data(), ...change}, query),
        throwsA(isA<DatabaseFailure>()),
      );
    }
  });
  test(
    'contract rejects extra model output and unknown or contradictory checks',
    () {
      final selected = (id: room, memberId: member, cursor: null);
      final input = <String, Object?>{
        'classId': room,
        'name': 'Garden studio',
        'featureSchemaVersion': 'upcycle.descriptive.v1',
        'cutoff': [150, 0],
        'learner': row(member, 'Sam Lee'),
        'modelVersion': candidateVersion,
        'current': {
          'status': 'incompatible_data',
          'reasonCode': 'native_units',
        },
        'checks': [
          {
            'start': [100, 0],
            'end': [120, 0],
            'createdAt': [122, 0],
            'modelVersion': candidateVersion,
            'status': 'incompatible_data',
            'reasonCode': 'native_units',
          },
        ],
        'next': null,
      };
      expect(
        AnalyticsReport.parse(
          input,
          selected,
        ).checks.single.created.millisecondsSinceEpoch,
        122000,
      );
      for (final extra in [
        {'modelVersion': 'unknown'},
        {'predictedAt': null},
        {
          'current': {'status': 'predicted', 'reasonCode': 'native_units'},
        },
        {
          'current': {
            'status': 'insufficient_data',
            'reasonCode': 'coverage_gap',
          },
        },
        {'learner': row(room, 'Other')},
      ]) {
        expect(
          () => AnalyticsReport.parse({...input, ...extra}, selected),
          throwsA(isA<DatabaseFailure>()),
        );
      }
    },
  );
  testWidgets(
    'loading then empty class and denied learner never reveal roster',
    (t) async {
      final r = await _open(t, loading: true, empty: true);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      r.wait!.complete();
      await t.pumpAndSettle();
      expect(find.text('No enrolled learners'), findsOneWidget);
      r.notify(false);
      await t.pumpAndSettle();
      expect(find.text('Analytics unavailable'), findsOneWidget);
      expect(r.requests, 1);
    },
  );
  testWidgets('non educator never issues a protected request', (t) async {
    final r = await _open(t, educator: false);
    expect(r.requests, 0);
    expect(find.text('Analytics unavailable'), findsOneWidget);
  });
  testWidgets(
    'wide breakdown has per-signal text, coverage and voluntary guidance only',
    (t) async {
      await _open(t, width: 1200);
      expect(find.text('1 of 2 learners covered'), findsNWidgets(7));
      await press(t, 'Sam Lee');
      expect(find.text('Plan a check-in'), findsOneWidget);
      expect(find.textContaining('work was available'), findsOneWidget);
      expect(find.textContaining('Never grade'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Low'), findsNothing);
      expect(find.text('Medium'), findsNothing);
      expect(find.text('High'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'zero activity, incompatible inputs, service errors and removal are distinct',
    (t) async {
      final r = await _open(t);
      expect(find.text('1 of 2 learners with full coverage'), findsOneWidget);
      await press(t, 'Sam Lee');
      expect(find.textContaining('No recorded activity'), findsOneWidget);
      expect(find.text('Incompatible data'), findsOneWidget);
      expect(find.text('No saved checks yet.'), findsOneWidget);
      r.result = Availability.error;
      await t.tap(find.byTooltip('Refresh analytics'));
      await t.pumpAndSettle();
      expect(find.text('Service unavailable'), findsOneWidget);
      r.fail = true;
      await t.tap(find.byTooltip('Refresh analytics'));
      await t.pumpAndSettle();
      expect(find.text('Analytics unavailable'), findsOneWidget);
      expect(find.text('Sam Lee'), findsNothing);
      r.fail = false;
      await press(t, 'Retry');
      expect(find.text('Sam Lee'), findsOneWidget);
      r.notify(false);
      await t.pumpAndSettle();
      expect(find.text('Sam Lee'), findsNothing);
    },
  );
  testWidgets('missing coverage stays unavailable on narrow enlarged display', (
    t,
  ) async {
    await _open(t, width: 320, scale: 1.6);
    await press(t, 'Tess');
    expect(find.text('Insufficient data'), findsOneWidget);
    expect(find.text('Unavailable'), findsNWidgets(7));
    expect(find.textContaining('missing records'), findsOneWidget);
    expect(find.textContaining('No recorded activity'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
