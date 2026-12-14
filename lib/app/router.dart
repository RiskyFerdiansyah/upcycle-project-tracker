import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/application/session_controller.dart';
import '../features/auth/domain/session_repository.dart';
import '../features/projects/application/project_providers.dart';
import '../features/profile/domain/user_record.dart';
import '../features/workspace/application/workspace_access_provider.dart';
import '../features/workspace/domain/workspace_access.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/gallery/community_gallery_screen.dart';
import '../screens/home/home_dashboard.dart';
import '../screens/my_projects/my_projects_screen.dart';
import '../screens/onboarding/onboarding_1.dart';
import '../screens/onboarding/onboarding_2.dart';
import '../screens/onboarding/onboarding_3.dart';
import '../screens/profile/account_details_screen.dart';
import '../screens/profile/user_profile_screen.dart';
import '../screens/project/create_edit_project_screen.dart';
import '../screens/project/project_details_screen.dart';
import '../screens/project/private_project_screen.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/workspace/workspace_screen.dart';
import '../theme/app_tokens.dart';
import '../widgets/async_content.dart';
import '../widgets/onboarding/onboarding_template.dart';
import 'app_configuration.dart';
import 'destinations.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final initialLocation = ref.watch(appConfigurationProvider).initialLocation;
  // Pushed screens have direct route handlers, so their URLs can be restored.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final router = GoRouter(
    initialLocation: initialLocation,
    redirect: (context, state) => _redirect(
      state,
      ref.read(sessionControllerProvider),
      () => resolvedWorkspaceAccess(ref.read(workspaceAccessProvider)),
    ),
    errorBuilder: (_, _) => const _RouteNotice(
      title: 'Page not found',
      message: 'This address does not match an Upcycle destination.',
    ),
    routes: [
      GoRoute(
        path: AppRoute.splash.path,
        name: AppRoute.splash.name,
        builder: (context, _) => SplashScreen(
          onFinished: () => context.goNamed(AppRoute.onboarding.name),
        ),
      ),
      GoRoute(
        path: AppRoute.onboarding.path,
        name: AppRoute.onboarding.name,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: AppInteraction.duration(
            context,
            const Duration(milliseconds: 260),
          ),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
          child: OnboardingTemplate(
            pages: const [onboardingPage1, onboardingPage2, onboardingPage3],
            onComplete: () => context.pushNamed<void>(AppRoute.login.name),
          ),
        ),
      ),
      GoRoute(
        path: AppRoute.login.path,
        name: AppRoute.login.name,
        builder: (_, state) => LoginScreen(
          returnTo: _resumeLocation(state.uri.queryParameters['from']),
          message: state.extra is LoginMessage
              ? (state.extra as LoginMessage).text
              : null,
        ),
      ),
      GoRoute(
        path: AppRoute.register.path,
        name: AppRoute.register.name,
        builder: (_, state) => RegisterScreen(
          returnTo: _resumeLocation(state.uri.queryParameters['from']),
        ),
      ),
      GoRoute(
        path: AppRoute.session.path,
        name: AppRoute.session.name,
        builder: (_, _) => const _SessionStatus(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeDashboard(navigationShell: shell),
        branches: [
          _branch(AppRoute.home, const HomeDashboardContent()),
          _branch(AppRoute.explore, const CommunityGalleryContent()),
          _branch(AppRoute.projects, const MyProjectsContent()),
          _branch(AppRoute.profile, const UserProfileContent()),
        ],
      ),
      GoRoute(
        path: AppRoute.accountDetails.path,
        name: AppRoute.accountDetails.name,
        builder: (_, _) => Consumer(
          builder: (_, ref, _) => AccountDetailsScreen(
            key: ValueKey(ref.watch(activeSessionProvider)?.accountId),
          ),
        ),
      ),
      GoRoute(
        path: AppRoute.createProject.path,
        name: AppRoute.createProject.name,
        builder: (_, _) => const _CreateProjectDestination(),
      ),
      for (final route in [
        AppRoute.privateProjectDetails,
        AppRoute.privateProjectEdit,
      ])
        GoRoute(
          path: route.path,
          name: route.name,
          builder: (_, state) => _PrivateProjectDestination(
            projectId: state.pathParameters['projectId']!,
            editing: route == AppRoute.privateProjectEdit,
          ),
        ),
      for (final route in [
        AppRoute.projectDetails,
        AppRoute.editProject,
        AppRoute.recreateProject,
      ])
        GoRoute(
          path: route.path,
          name: route.name,
          builder: (_, state) => _ProjectDestination(
            route: route,
            projectId: state.pathParameters['projectId']!,
          ),
        ),
      GoRoute(
        path: AppRoute.workspaces.path,
        name: AppRoute.workspaces.name,
        builder: (_, _) => const WorkspaceScreen(),
      ),
      GoRoute(
        path: AppRoute.educationAccess.path,
        name: AppRoute.educationAccess.name,
        builder: (_, _) => const EducationAccessScreen(),
      ),
      for (final (route, context) in [
        (AppRoute.education, null),
        (AppRoute.learning, EducationContext.learning),
        (AppRoute.teaching, EducationContext.teaching),
      ])
        GoRoute(
          path: route.path,
          name: route.name,
          builder: (_, _) =>
              EducationWorkspaceScreen(educationContext: context),
        ),
    ],
  );
  String? lastAccount;
  ref.listen(sessionControllerProvider, (_, next) {
    final nextAccount = next.asData?.value?.accountId;
    final replaced =
        lastAccount != null &&
        nextAccount != null &&
        lastAccount != nextAccount;
    if (next is AsyncData<AppSession?>) lastAccount = nextAccount;
    if (replaced) {
      router.goNamed(AppRoute.home.name);
    } else {
      router.refresh();
    }
  }, fireImmediately: true);
  ref.listen(workspaceAccessProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(AppRoute route, Widget child) =>
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: route.path,
          name: route.name,
          pageBuilder: (_, state) => NoTransitionPage<void>(
            key: state.pageKey,
            child: Consumer(
              builder: (context, ref, _) {
                final accountId = ref.watch(
                  activeSessionProvider.select((session) => session?.accountId),
                );
                return KeyedSubtree(key: ValueKey(accountId), child: child);
              },
            ),
          ),
        ),
      ],
    );

String? _redirect(
  GoRouterState state,
  AsyncValue<AppSession?> identity,
  WorkspaceAccess? Function() educationAccess,
) {
  final path = state.matchedLocation;
  if (identity.isLoading || identity.hasError) {
    if (path == AppRoute.session.path) return null;
    return Uri(
      path: AppRoute.session.path,
      queryParameters: {'from': state.uri.toString()},
    ).toString();
  }
  if (path == AppRoute.session.path) {
    final destination = _localLocation(state.uri.queryParameters['from']);
    if (destination != null && destination.path != AppRoute.session.path) {
      return destination.toString();
    }
    return AppRoute.splash.path;
  }
  if (state.error != null) return null;

  final session = identity.asData?.value;
  final public = [
    AppRoute.splash.path,
    AppRoute.onboarding.path,
    AppRoute.login.path,
    AppRoute.register.path,
  ].contains(path);

  if (session == null) {
    if (public) return null;
    return Uri(
      path: AppRoute.login.path,
      queryParameters: {'from': state.uri.toString()},
    ).toString();
  }

  if (public) {
    return _resumeLocation(state.uri.queryParameters['from']) ??
        (session.profile?.lastWorkspace == WorkspacePreference.education
            ? AppRoute.education.path
            : AppRoute.home.path);
  }
  if (path == AppRoute.education.path ||
      path == AppRoute.learning.path ||
      path == AppRoute.teaching.path) {
    final access = educationAccess();
    if (access == null) return null;
    if (path == AppRoute.education.path) {
      return switch (access.authorizedContext(
        session.profile?.lastEducationContext,
      )) {
        EducationContext.learning => AppRoute.learning.path,
        EducationContext.teaching => AppRoute.teaching.path,
        null => AppRoute.home.path,
      };
    }
    final context = path == AppRoute.learning.path
        ? EducationContext.learning
        : EducationContext.teaching;
    return access.allows(context) ? null : AppRoute.home.path;
  }
  return null;
}

String? _resumeLocation(String? from) {
  final location = _localLocation(from);
  if (location == null) return null;
  final path = location.path;
  if (path.startsWith('/community/') ||
      path == AppRoute.profile.path ||
      path == AppRoute.accountDetails.path ||
      path == AppRoute.workspaces.path ||
      path == AppRoute.educationAccess.path ||
      path == AppRoute.education.path ||
      path == AppRoute.learning.path ||
      path == AppRoute.teaching.path) {
    return location.toString();
  }
  return null;
}

Uri? _localLocation(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  final location = Uri.tryParse(from);
  if (location == null ||
      location.hasAuthority ||
      location.hasScheme ||
      location.path.startsWith('//') ||
      location.path.contains('\\')) {
    return null;
  }
  return location;
}

class _SessionStatus extends ConsumerWidget {
  const _SessionStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final identity = ref.watch(sessionControllerProvider);
    final busy = ref.watch(authActionsProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: identity.hasError
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AsyncContent.error(
                        title: 'Your session could not be restored',
                        message:
                            (identity.error is AuthFailure
                                    ? identity.error as AuthFailure
                                    : const AuthFailure(AuthIssue.unexpected))
                                .message,
                        onRetry: () => ref
                            .read(sessionControllerProvider.notifier)
                            .retry(),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final router = GoRouter.of(context);
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await ref
                                      .read(authActionsProvider.notifier)
                                      .signOut();
                                  router.goNamed(AppRoute.onboarding.name);
                                } on AuthFailure catch (failure) {
                                  if (messenger.mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(content: Text(failure.message)),
                                    );
                                  }
                                }
                              },
                        child: const Text('Log out'),
                      ),
                    ],
                  )
                : AsyncContent.loading(message: 'Restoring your session'),
          ),
        ),
      ),
    );
  }
}

class _CreateProjectDestination extends ConsumerWidget {
  const _CreateProjectDestination();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(prototypeIdentityProvider)) {
      return const CreateEditProjectScreen();
    }
    final accountId = ref.watch(activeSessionProvider)?.accountId;
    if (accountId == null) return const SizedBox.shrink();
    return PrivateProjectForm(key: ValueKey(accountId), accountId: accountId);
  }
}

class _PrivateProjectDestination extends ConsumerWidget {
  const _PrivateProjectDestination({
    required this.projectId,
    required this.editing,
  });

  final String projectId;
  final bool editing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountId = ref.watch(activeSessionProvider)?.accountId;
    if (accountId == null) return const SizedBox.shrink();
    if (ref.watch(prototypeIdentityProvider)) {
      return const _RouteNotice(
        title: 'Private project unavailable',
        message: 'Sign in through local Firebase to access private drafts.',
      );
    }
    return PrivateProjectScreen(
      key: ValueKey((accountId, projectId)),
      accountId: accountId,
      projectId: projectId,
      editing: editing,
    );
  }
}

class _ProjectDestination extends ConsumerWidget {
  const _ProjectDestination({required this.route, required this.projectId});

  final AppRoute route;
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prototype = ref.watch(prototypeIdentityProvider);
    final store = ref.watch(projectStoreProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final project = prototype
            ? store.findById(projectId)
            : store.gallery.where((item) => item.id == projectId).firstOrNull;
        if (project == null ||
            (!prototype && route != AppRoute.projectDetails)) {
          return const _RouteNotice(
            title: 'Project not found',
            message: 'This project is unavailable in the current demo session.',
          );
        }
        if (route == AppRoute.projectDetails) {
          return ProjectDetailsScreen(
            project: project,
            readOnlyDemo: !prototype,
          );
        }
        return CreateEditProjectScreen(
          project: project,
          isRecreation: route == AppRoute.recreateProject,
        );
      },
    );
  }
}

class _RouteNotice extends ConsumerWidget {
  const _RouteNotice({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(activeSessionProvider) != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Upcycle')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: AsyncContent.empty(
              title: title,
              message: message,
              action: (
                label: signedIn ? 'Community home' : 'Back to introduction',
                onPressed: () => context.goNamed(
                  signedIn ? AppRoute.home.name : AppRoute.onboarding.name,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
