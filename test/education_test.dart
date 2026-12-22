import 'dart:async';

import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/education/application/education_providers.dart';
import 'package:dart_application/features/education/domain/classroom.dart';
import 'package:dart_application/features/education/presentation/class_screen.dart';
import 'package:dart_application/features/education/presentation/dashboard.dart';
import 'package:dart_application/features/education/presentation/forms.dart';
import 'package:dart_application/features/workspace/application/workspace_access_provider.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const id = 'a1234567890123456789';
const fields = ClassFields(
  'Tin garden',
  'A herb planter',
  'Workshop',
  'Autumn',
  'garden',
);
const access = (
  educator: true,
  learningCount: 1,
  recipient: '0123456789abcdef',
  sequence: 1,
);

class _Repo extends Fake implements EducationRepository {
  final changes = StreamController<EducationAccess?>.broadcast();
  bool denied = false;
  bool twoClasses = false;
  int reads = 0;
  @override
  Future<IssuedToken> issueCode(
    String classId,
    int days,
    int uses,
    String requestId,
  ) async => (token: 'synthetic one-time value', expiresAt: DateTime(2027));

  Classroom room(ClassRole role) => Classroom(
    id,
    role,
    fields,
    1,
    false,
    role == ClassRole.educator ? 1 : null,
    false,
  );
  @override
  Stream<EducationAccess?> watchAccess() async* {
    yield access;
    yield* changes.stream;
  }

  @override
  Future<Classroom> detail(String classId, ClassRole role) async {
    reads++;
    if (denied || classId != id) {
      throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    }
    return room(role);
  }

  @override
  Future<ClassPage<Classroom>> classes(ClassRole role, String? after) async => (
    rows: [
      room(role),
      if (twoClasses)
        Classroom(
          'b1234567890123456789',
          role,
          const ClassFields(
            'Denim studio',
            'Reuse denim',
            'Workshop',
            'Autumn',
            'tote',
          ),
          1,
          false,
          role == ClassRole.educator ? 2 : null,
          false,
        ),
    ],
    next: null,
  );
  @override
  Future<ClassPage<ManagementRow>> manage(
    String classId,
    Panel panel,
    String? after,
  ) async => (rows: <ManagementRow>[], next: null);
}

void main() {
  test(
    'malformed, inactive and wrong-scope access signals cannot open Education',
    () {
      final raw = {
        'scope': 'synthetic-education',
        'active': true,
        'educator': true,
        'sequence': 1,
        'recipient': access.recipient,
        'schemaVersion': 1,
        'learningCount': 1,
      };
      expect(parseAccess(raw), access);
      for (final bad in [
        {'active': false},
        {'educator': 'yes'},
        {'scope': 'community'},
        {'learningCount': -1},
        {'recipient': 'me'},
      ]) {
        expect(parseAccess({...raw, ...bad}), isNull);
      }
      expect(parseAccess(null), isNull);
    },
  );

  test(
    'typed class records reject wrong-role projections and untrusted covers',
    () {
      final row = {
        'id': id,
        'role': 'student',
        'revision': 1,
        'status': 'active',
        ...fields.toMap(),
      };
      expect(Classroom.parse(row, ClassRole.student).manages, isFalse);
      for (final bad in [
        {'role': 'educator'},
        {'coverPath': '../private'},
        {'studentCount': 1},
        {'status': 'deleted'},
        {'id': 'junk'},
      ]) {
        expect(
          () => Classroom.parse({...row, ...bad}, ClassRole.student),
          throwsA(isA<DatabaseFailure>()),
        );
      }
      final archived = Classroom.parse({
        ...row,
        'role': 'educator',
        'studentCount': 2,
        'canDelete': false,
        'status': 'archived',
      }, ClassRole.educator);
      expect(archived.manages, isFalse);
    },
  );

  test('request IDs are distinct and use the safe wire alphabet', () {
    final keys = List.generate(60, (_) => newRequestId()).toSet();
    expect(keys, hasLength(60));
    expect(
      keys.every((v) => RegExp(r'^[a-zA-Z0-9_-]{24}$').hasMatch(v)),
      isTrue,
    );
  });

  test(
    'enrollment errors do not echo submitted credentials or backend errors',
    () {
      expect(
        educationError(
          const DatabaseFailure(
            DatabaseIssue.failedPrecondition,
            reason: 'invalid-enrollment',
          ),
        ),
        contains('expired'),
      );
      expect(
        educationError(const DatabaseFailure(DatabaseIssue.alreadyExists)),
        contains('already belong'),
      );
      expect(educationError(Exception('secret')), isNot(contains('secret')));
      expect(
        educationError(
          const DatabaseFailure(
            DatabaseIssue.unavailable,
            reason: 'join-limit',
          ),
        ),
        contains('minute'),
      );
    },
  );

  Future<_Repo> mount(WidgetTester tester, Widget child) async {
    final repo = _Repo();
    addTearDown(repo.changes.close);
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
            builder: (_, ref, child) {
              final signal = ref.watch(educationAccessProvider);
              return signal.isLoading ? const SizedBox.shrink() : child!;
            },
            child: child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('a dismissed code stays hidden across management panels', (
    tester,
  ) async {
    await mount(tester, const ClassScreen((role: ClassRole.educator, id: id)));
    await tester.tap(find.text('Class codes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Generate code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generate code'));
    await tester.pumpAndSettle();
    expect(find.text('synthetic one-time value'), findsOneWidget);
    await tester.ensureVisible(find.text('Dismiss credential'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dismiss credential'));
    await tester.pumpAndSettle();
    for (final label in ['Students', 'Class codes']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('synthetic one-time value'), findsNothing);
    }
  });

  test(
    'isolated workspace ignores student claims and requires both teaching checks',
    () async {
      for (final verified in [false, true]) {
        final changes = StreamController<EducationAccess?>()..add(access);
        addTearDown(changes.close);
        final container = ProviderContainer(
          overrides: [
            prototypeIdentityProvider.overrideWithValue(false),
            activeSessionProvider.overrideWithValue(
              AppSession(accountId: 'one'),
            ),
            isolatedEducationProvider.overrideWithValue(true),
            workspaceClaimsProvider('one').overrideWith(
              (ref) => Stream.value((learning: true, teaching: verified)),
            ),
            educationAccessProvider.overrideWith((ref) => changes.stream),
          ],
        );
        addTearDown(container.dispose);
        final state = container.listen(workspaceAccessProvider, (_, _) {});
        await container.read(workspaceClaimsProvider('one').future);
        await container.read(educationAccessProvider.future);
        await container.pump();
        expect(state.read().requireValue, (learning: true, teaching: verified));
        final revoked = Completer<void>();
        container.listen(educationAccessProvider, (_, next) {
          if (next.asData?.value?.sequence == 2 && !revoked.isCompleted) {
            revoked.complete();
          }
        });
        changes.add((
          educator: false,
          learningCount: 0,
          recipient: access.recipient,
          sequence: 2,
        ));
        await revoked.future.timeout(const Duration(seconds: 3));
        await container.pump();
        expect(state.read().requireValue, (learning: false, teaching: false));
      }
    },
  );

  for (final scale in [1.0, 2.0]) {
    testWidgets('class cards adapt to desktop text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = await mount(
        tester,
        MediaQuery(
          data: MediaQueryData(
            size: const Size(1200, 1000),
            textScaler: TextScaler.linear(scale),
          ),
          child: const EducationDashboard(ClassRole.educator),
        ),
      );
      repo.twoClasses = true;
      await tester.tap(find.byTooltip('Refresh classes'));
      await tester.pumpAndSettle();
      final a = tester.getTopLeft(find.text('Tin garden'));
      final b = tester.getTopLeft(find.text('Denim studio'));
      expect(b.dx > a.dx, scale == 1);
      expect(b.dy > a.dy, scale == 2);
      expect(tester.takeException(), isNull);
    });
  }
  for (final role in ClassRole.values) {
    testWidgets('compact ${role.name} home only exposes relevant actions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mount(tester, EducationDashboard(role));
      expect(find.text('Tin garden'), findsOneWidget);
      expect(
        find.text('Create class'),
        role == ClassRole.educator ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Join another class'),
        role == ClassRole.student ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('Classes'));
      await tester.pumpAndSettle();
      expect(find.text('My classes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'removal invalidates visible class even while another membership remains',
    (tester) async {
      final repo = await mount(
        tester,
        const ClassScreen((role: ClassRole.student, id: id)),
      );
      expect(find.text('Tin garden'), findsOneWidget);
      expect(find.text('Edit class'), findsNothing);
      repo.denied = true;
      repo.changes.add((
        educator: true,
        learningCount: 1,
        recipient: access.recipient,
        sequence: 2,
      ));
      await tester.pumpAndSettle();
      expect(repo.reads, 2);
      expect(find.text('Tin garden'), findsNothing);
      expect(find.text('Class unavailable'), findsOneWidget);
      repo.denied = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Tin garden'), findsOneWidget);
      repo.changes.add(null);
      await tester.pumpAndSettle();
      expect(find.text('Tin garden'), findsNothing);
    },
  );
  testWidgets('form rejects empty fields before mutation', (tester) async {
    await mount(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: ClassForm(onSaved: (_) => fail('empty'), onCancel: () {}),
        ),
      ),
    );
    await tester.tap(find.text('Save class'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the class name.'), findsOneWidget);
    expect(find.text('Enter the academic period.'), findsOneWidget);
  });
  testWidgets('join hides the credential and rejects blank input', (
    tester,
  ) async {
    await mount(tester, const Scaffold(body: JoinClass('0123456789abcdef')));
    expect(
      tester.widget<TextField>(find.byType(TextField)).obscureText,
      isTrue,
    );
    await tester.tap(find.text('Join class'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a code or invitation.'), findsOneWidget);
  });
}
