import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_configuration.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/firebase/firebase_services.dart';
import '../../../core/firebase/trusted_callable.dart';
import '../../profile/domain/user_record.dart';
import '../data/demo_account.dart';
import '../data/firebase_session_repository.dart';
import '../domain/session_repository.dart';

final demoAccountProvider = Provider<DemoAccountStore>((ref) {
  final account = DemoAccountStore();
  ref.onDispose(account.dispose);
  return account;
});

final prototypeIdentityProvider = Provider<bool>(
  (ref) => ref.watch(firebaseEnvironmentProvider).isPrototype,
);

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  // DemoScope supplies a fixed visitor. Keep the login observer out of the
  // public build even when tree shaking retains the provider declaration.
  if (publicDemo) throw const AuthFailure(AuthIssue.unavailable);
  if (ref.watch(prototypeIdentityProvider)) {
    return ref.watch(demoAccountProvider);
  }
  final services = ref.watch(firebaseServicesProvider).requireValue!;
  final config = services.configuration;
  return FirebaseSessionRepository(
    services.auth,
    ref.watch(databaseHelperProvider.future),
    loginObserver:
        config != null &&
            config.host == '127.0.0.1' &&
            config.authPort == 39099 &&
            config.firestorePort == 38080 &&
            config.functionsPort == 35001 &&
            config.storagePort == 39199
        ? TrustedCallable(services.auth, config, LocalCommand.education)
        : null,
  );
});

final _accountIdProvider = StreamProvider<String?>(
  (ref) => ref.watch(sessionRepositoryProvider).watchAccountId(),
  retry: (_, _) => null,
);

final _accountBootstrapProvider = FutureProvider<AppSession?>((ref) async {
  final identity = ref.watch(_accountIdProvider);
  final repository = ref.watch(sessionRepositoryProvider);
  final uid = identity.asData?.value;
  return uid == null ? null : repository.restore(uid);
}, retry: (_, _) => null);

final sessionControllerProvider =
    NotifierProvider<SessionController, AsyncValue<AppSession?>>(
      SessionController.new,
    );

final activeSessionProvider = Provider<AppSession?>((ref) {
  final session = ref.watch(sessionControllerProvider);
  return session.isLoading ? null : session.asData?.value;
});

class SessionController extends Notifier<AsyncValue<AppSession?>> {
  @override
  AsyncValue<AppSession?> build() {
    final identity = ref.watch(_accountIdProvider);
    final repository = ref.watch(sessionRepositoryProvider);
    if (repository is DemoAccountStore) {
      return AsyncData(repository.currentSession);
    }
    if (identity.isLoading) return const AsyncLoading();
    if (identity case AsyncError(:final error, :final stackTrace)) {
      return AsyncError(error, stackTrace);
    }
    if (identity.asData?.value == null) return const AsyncData(null);
    final profile = ref.watch(_accountBootstrapProvider);
    return profile.isLoading ? const AsyncLoading() : profile;
  }

  void retry() {
    if (ref.read(_accountIdProvider).hasError) {
      ref.invalidate(_accountIdProvider);
    } else {
      ref.invalidate(_accountBootstrapProvider);
    }
  }

  void confirmEmailVerified(String accountId) {
    final session = state.asData?.value;
    if (session == null || session.accountId != accountId || state.isLoading) {
      return;
    }
    state = AsyncData(session.copyWith(emailVerified: true));
  }

  void acceptProfile(UserRecord profile) {
    final session = state.asData?.value;
    if (session == null ||
        session.accountId != profile.key.id ||
        state.isLoading) {
      return;
    }
    state = AsyncData(session.copyWith(profile: profile));
  }
}

final authActionsProvider = NotifierProvider<AuthActions, bool>(
  AuthActions.new,
);

class AuthActions extends Notifier<bool> {
  @override
  bool build() => false;

  Future<T?> run<T>(Future<T> Function(SessionRepository) operation) async {
    if (state) return null;
    final repository = ref.read(sessionRepositoryProvider);
    state = true;
    try {
      return await operation(repository);
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<void> signOut() => run((repository) async {
    await repository.signOut();
    if (ref.mounted) ref.invalidate(_accountIdProvider);
  });
}
