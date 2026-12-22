import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_services.dart';
import '../../auth/application/session_controller.dart';
import '../../education/application/education_providers.dart';
import '../data/firebase_workspace_access.dart';
import '../domain/workspace_access.dart';

final workspaceAccessSourceProvider = Provider<WorkspaceAccessSource>(
  (ref) => FirebaseWorkspaceAccess(
    ref.watch(firebaseServicesProvider).requireValue!.auth,
  ),
);

final workspaceClaimsProvider = StreamProvider.autoDispose
    .family<WorkspaceAccess, String>((ref, uid) {
      final source = ref.watch(workspaceAccessSourceProvider);
      final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
      ref.onDispose(lifecycle.dispose);
      return Stream<void>.multi((events) {
        final timer = Timer.periodic(
          const Duration(seconds: 30),
          (_) => events.add(null),
        );
        events.onCancel = timer.cancel;
        events.add(null);
      }).asyncMap((_) => source.readCurrent(uid)).distinct();
    }, retry: (_, _) => null);

final workspaceAccessProvider = Provider<AsyncValue<WorkspaceAccess>>((ref) {
  if (ref.watch(prototypeIdentityProvider)) {
    final session = ref.watch(activeSessionProvider);
    return AsyncData((
      learning: session?.canAccess(EducationContext.learning) ?? false,
      teaching: session?.canAccess(EducationContext.teaching) ?? false,
    ));
  }
  final uid = ref.watch(
    activeSessionProvider.select((session) => session?.accountId),
  );
  if (uid == null) return const AsyncData(noEducationAccess);
  final claims = ref.watch(workspaceClaimsProvider(uid));
  if (!ref.watch(isolatedEducationProvider)) return claims;
  final signal = ref.watch(educationAccessProvider);
  if (signal.isLoading || claims.isLoading) return const AsyncLoading();
  final access = signal.asData?.value;
  return AsyncData((
    learning: (access?.learningCount ?? 0) > 0,
    teaching: access?.educator == true && claims.asData?.value.teaching == true,
  ));
});

WorkspaceAccess? resolvedWorkspaceAccess(AsyncValue<WorkspaceAccess> access) {
  if (access.isLoading) return null;
  return access.asData?.value ?? noEducationAccess;
}
