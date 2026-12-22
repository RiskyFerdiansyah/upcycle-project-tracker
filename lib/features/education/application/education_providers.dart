import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_configuration.dart';
import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/firebase_services.dart';
import '../../../core/firebase/trusted_callable.dart';
import '../../auth/application/session_controller.dart';
import '../data/local_education.dart';
import '../domain/classroom.dart';
import '../domain/analytics.dart';
import '../domain/assignment.dart';
import '../domain/learning.dart';

part 'assignment_providers.dart';
part 'learning_providers.dart';

final isolatedEducationProvider = Provider<bool>((ref) {
  if (publicDemo) return false;
  final env = ref.watch(firebaseEnvironmentProvider);
  return env.selection == 'emulator' &&
      env.authPort == '39099' &&
      env.firestorePort == '38080' &&
      env.functionsPort == '35001' &&
      env.storagePort == '39199';
});

final educationRepositoryProvider =
    FutureProvider.autoDispose<EducationRepository>((ref) async {
      if (publicDemo) {
        throw const DatabaseFailure(DatabaseIssue.permissionDenied);
      }
      // Saving a workspace preference must not restart the access stream.
      final uid = ref.watch(
        activeSessionProvider.select((session) => session?.accountId),
      );
      if (!ref.watch(isolatedEducationProvider) || uid == null) {
        throw const DatabaseFailure(DatabaseIssue.permissionDenied);
      }
      final services = ref.watch(firebaseServicesProvider).requireValue!;
      final scope = ref.watch(databaseAccountScopeProvider);
      if (scope == null || scope.uid != uid) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      final db = await ref.watch(databaseHelperProvider.future);
      return LocalEducation(
        db as EducationMonitor,
        scope,
        TrustedCallable(
          services.auth,
          services.configuration!,
          LocalCommand.education,
        ),
      );
    }, retry: (_, _) => null);

final educationAccessProvider = StreamProvider.autoDispose<EducationAccess?>((
  ref,
) async* {
  if (!ref.watch(isolatedEducationProvider)) {
    yield null;
    return;
  }
  final repo = await ref.watch(educationRepositoryProvider.future);
  if (ref.mounted) yield* repo.watchAccess();
}, retry: (_, _) => null);

String newRequestId() {
  final random = Random.secure();
  return base64Url.encode(List.generate(18, (_) => random.nextInt(256)));
}

EducationRepository _authorizedRepository(Ref ref) {
  final signal = ref.watch(educationAccessProvider);
  if (signal.isLoading || signal.asData?.value == null) {
    throw const DatabaseFailure(DatabaseIssue.permissionDenied);
  }
  return ref.watch(educationRepositoryProvider).requireValue;
}

typedef ClassKey = ({ClassRole role, String id});
typedef ClassQuery = ({ClassRole role, String? after});
typedef PanelQuery = ({String id, Panel panel, String? after});

final analyticsProvider = FutureProvider.autoDispose
    .family<AnalyticsReport, AnalyticsQuery>((ref, query) {
      final repo = _authorizedRepository(ref);
      if (ref.watch(educationAccessProvider).asData?.value?.educator != true) {
        throw const DatabaseFailure(DatabaseIssue.permissionDenied);
      }
      return repo.analytics(query);
    }, retry: (_, _) => null);

final classNoticesProvider = FutureProvider.autoDispose
    .family<ClassPage<ClassNotice>, ClassQuery>(
      (ref, q) => _authorizedRepository(ref).notices(q.role, q.after),
      retry: (_, _) => null,
    );

final classesProvider = FutureProvider.autoDispose
    .family<ClassPage<Classroom>, ClassQuery>(
      (ref, q) => _authorizedRepository(ref).classes(q.role, q.after),
      retry: (_, _) => null,
    );
final classDetailProvider = FutureProvider.autoDispose
    .family<Classroom, ClassKey>(
      (ref, q) => _authorizedRepository(ref).detail(q.id, q.role),
      retry: (_, _) => null,
    );
final managementProvider = FutureProvider.autoDispose
    .family<ClassPage<ManagementRow>, PanelQuery>(
      (ref, q) => _authorizedRepository(ref).manage(q.id, q.panel, q.after),
      retry: (_, _) => null,
    );
