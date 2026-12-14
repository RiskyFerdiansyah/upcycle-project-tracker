import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_services.dart';
import '../../auth/application/session_controller.dart';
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
  return uid == null
      ? const AsyncData(noEducationAccess)
      : ref.watch(workspaceClaimsProvider(uid));
});

WorkspaceAccess? resolvedWorkspaceAccess(AsyncValue<WorkspaceAccess> access) {
  if (access.isLoading) return null;
  return access.asData?.value ?? noEducationAccess;
}
