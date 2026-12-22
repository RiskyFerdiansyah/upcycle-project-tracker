import 'dart:async';

import 'package:dart_application/app/destinations.dart';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/domain/session_repository.dart';
import 'package:dart_application/features/community/application/social_providers.dart';
import 'package:dart_application/features/community/domain/social.dart';
import 'package:dart_application/features/community/presentation/community_activity.dart';
import 'package:dart_application/features/education/application/education_providers.dart';
import 'package:dart_application/features/education/domain/classroom.dart';
import 'package:dart_application/features/notifications/domain/preferences.dart';
import 'package:dart_application/features/notifications/presentation/settings_screen.dart';
import 'package:dart_application/features/workspace/application/workspace_access_provider.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

const record = <String, Object?>{
  'id': 'a1234567890123456789',
  'classId': 'c1234567890123456789',
  'assignmentId': 'd1234567890123456789',
  'createdAt': 1700000000000,
  'read': false,
};

class _Social extends Fake implements SocialRepository {
  NotificationPreferences saved = NotificationPreferences(
    0,
    NoticeOption.values.toSet(),
  );
  int saves = 0;
  Completer<void>? pause;
  bool offline = false;
  DatabaseIssue? failure;
  @override
  Future<NotificationPreferences> preferences() async {
    if (offline) throw Exception('private details');
    return saved;
  }

  @override
  Future<void> savePreferences(NotificationPreferences value) async {
    saves++;
    await pause?.future;
    if (failure case final issue?) throw DatabaseFailure(issue);
    saved = NotificationPreferences(value.revision + 1, value.enabled);
  }

  @override
  Future<SocialPage<CommunityEvent>> inbox(String? after) async =>
      SocialPage.fromMap({'rows': [], 'next': null}, CommunityEvent.fromMap);
}

class _ClassRepo extends Fake implements EducationRepository {
  bool read = false, denied = false;
  final requests = <ClassRole>[];
  @override
  Future<ClassPage<ClassNotice>> notices(ClassRole role, String? after) async {
    requests.add(role);
    if (denied) throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    return (
      rows: [
        parseClassNotice({...record, 'read': read}),
      ],
      next: null,
    );
  }

  @override
  Future<void> readNotice(ClassRole role, String id) async {
    if (denied) throw const DatabaseFailure(DatabaseIssue.permissionDenied);
    read = true;
  }
}

Future<void> _mount(
  WidgetTester t,
  Widget home, {
  _Social? social,
  _ClassRepo? classes,
  bool teaching = false,
  double width = 1200,
  double scale = 1,
}) async {
  await t.binding.setSurfaceSize(Size(width, 1050));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        isolatedEducationProvider.overrideWithValue(true),
        activeSessionProvider.overrideWithValue(AppSession(accountId: 'test')),
        socialRepositoryProvider.overrideWith((_) async => social ?? _Social()),
        educationRepositoryProvider.overrideWith(
          (_) async => classes ?? _ClassRepo(),
        ),
        educationAccessProvider.overrideWith((ref) async* {
          await ref.watch(educationRepositoryProvider.future);
          yield (
            educator: teaching,
            learningCount: 1,
            recipient: '0123456789abcdef',
            sequence: 1,
          );
        }),
        workspaceAccessProvider.overrideWith((ref) {
          if (ref.watch(educationAccessProvider).isLoading) {
            return const AsyncLoading();
          }
          return AsyncData((learning: true, teaching: teaching));
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test(
    'rejects malformed settings, private fields and invalid class links',
    () {
      final data = _Social().saved.toMap();
      expect(NotificationPreferences.parse(data).toMap(), data);
      for (final bad in [
        {'like': 1},
        {'revision': -1},
        {'uid': 'other'},
        {'showDetails': null},
      ]) {
        expect(
          () => NotificationPreferences.parse({...data, ...bad}),
          throwsA(isA<DatabaseFailure>()),
        );
      }
      for (final bad in [
        {'assignmentId': '../other'},
        {'read': 1},
        {'grade': 3},
        {'createdAt': -1},
      ]) {
        expect(
          () => parseClassNotice({...record, ...bad}),
          throwsA(isA<DatabaseFailure>()),
        );
      }
    },
  );
  testWidgets('settings deep link requires login', (t) async {
    await t.pumpWidget(testApp(initialLocation: AppRoute.settings.path));
    await t.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Project likes'), findsNothing);
  });
  testWidgets('load failure hides backend text and retry restores switches', (
    t,
  ) async {
    final social = _Social()..offline = true;
    await _mount(t, const SettingsScreen(), social: social);
    expect(find.text('Preferences unavailable'), findsOneWidget);
    expect(find.textContaining('private details'), findsNothing);
    social.offline = false;
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNWidgets(6));
    expect(find.text('Delete account'), findsNothing);
  });
  testWidgets(
    'cancel resets draft, duplicate saves wait for confirmation and reload',
    (t) async {
      final api = _Social()..pause = Completer<void>();
      await _mount(t, const SettingsScreen(), social: api);
      final likes = find.widgetWithText(SwitchListTile, 'Project likes');
      await t.tap(likes);
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(t.widget<SwitchListTile>(likes).value, isTrue);
      expect(api.saves, 0);
      await t.tap(likes);
      await t.pumpAndSettle();
      await t.tap(find.text('Save changes'));
      await t.pump();
      expect(find.bySemanticsLabel('Saving preferences'), findsOneWidget);
      expect(t.widget<SwitchListTile>(likes).onChanged, isNull);
      expect(api.saves, 1);
      api.pause!.complete();
      await t.pumpAndSettle();
      expect(api.saved.enabled, isNot(contains(NoticeOption.like)));
      expect(t.widget<SwitchListTile>(likes).value, isFalse);
      expect(find.text('Preferences saved'), findsOneWidget);
    },
  );
  testWidgets(
    'failed save retains draft and stale revision requires fresh read',
    (t) async {
      final api = _Social()..failure = DatabaseIssue.unavailable;
      await _mount(t, const SettingsScreen(), social: api);
      await t.tap(find.text('Project comments'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save changes'));
      await t.pumpAndSettle();
      expect(find.textContaining('Could not confirm'), findsOneWidget);
      api.failure = DatabaseIssue.conflict;
      await t.tap(find.text('Save changes'));
      await t.pumpAndSettle();
      await t.tap(find.text('Reload settings'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Project comments'),
            )
            .value,
        isTrue,
      );
      expect(api.saves, 2);
    },
  );
  testWidgets(
    'compact large text privacy switch and retained records are reachable',
    (t) async {
      final api = _Social();
      await _mount(
        t,
        const SettingsScreen(),
        social: api,
        width: 320,
        scale: 1.6,
      );
      for (final label in ['Show names and project titles', 'Save changes']) {
        await t.ensureVisible(find.text(label));
        await t.pumpAndSettle();
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }
      expect(api.saved.enabled, isNot(contains(NoticeOption.showDetails)));
      await t.ensureVisible(find.text('Review my projects'));
      await t.pumpAndSettle();
      expect(find.textContaining('Account deletion'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'compact learner marks read, denied refresh clears target and retry works',
    (t) async {
      final api = _ClassRepo();
      await _mount(
        t,
        const CommunityActivity(initialRole: ClassRole.student),
        classes: api,
        width: 320,
        scale: 1.6,
      );
      expect(find.text('Teaching'), findsNothing);
      await t.tap(find.byTooltip('Mark as read'));
      await t.pumpAndSettle();
      expect(api.read, isTrue);
      expect(find.bySemanticsLabel(RegExp('Read')), findsWidgets);
      api.denied = true;
      await t.tap(find.byTooltip('Refresh activity'));
      await t.pumpAndSettle();
      expect(find.text('Your submission was reviewed'), findsNothing);
      api.denied = false;
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Your submission was reviewed'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('dual-role groups isolate the visible notices', (t) async {
    final api = _ClassRepo();
    await _mount(t, const CommunityActivity(), classes: api, teaching: true);
    expect(api.requests, isEmpty);
    await t.tap(find.text('Teaching'));
    await t.pumpAndSettle();
    expect(find.text('New assignment submission'), findsOneWidget);
    await t.tap(find.text('Learning'));
    await t.pumpAndSettle();
    expect(find.text('New assignment submission'), findsNothing);
    expect(find.text('Your submission was reviewed'), findsOneWidget);
    expect(api.requests, [ClassRole.educator, ClassRole.student]);
  });
  testWidgets('unavailable teaching group never asks for notices', (t) async {
    final api = _ClassRepo();
    await _mount(
      t,
      const CommunityActivity(initialRole: ClassRole.educator),
      classes: api,
    );
    expect(api.requests, isEmpty);
    expect(find.text('Notifications unavailable'), findsOneWidget);
    await t.tap(find.text('Community'));
    await t.pumpAndSettle();
    expect(find.text('You’re all caught up'), findsOneWidget);
  });
}
