import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

enum AppRoute {
  splash('/'),
  onboarding('/onboarding'),
  login('/auth/login'),
  register('/auth/register'),
  session('/auth/session'),
  home('/community/home'),
  explore('/community/explore'),
  projects('/community/projects'),
  profile('/profile'),
  accountDetails('/profile/account'),
  createProject('/community/project/new'),
  projectDetails('/community/project/:projectId'),
  editProject('/community/project/:projectId/edit'),
  privateProjectDetails('/community/projects/:projectId'),
  privateProjectEdit('/community/projects/:projectId/edit'),
  recreateProject('/community/project/:projectId/recreate'),
  workspaces('/workspaces'),
  educationAccess('/workspaces/education-access'),
  education('/education'),
  learning('/education/student/home'),
  teaching('/education/educator/home');

  const AppRoute(this.path);

  final String path;

  /// An in-app push returns to its caller. A direct link has a safe
  /// destination when there is no page to pop.
  void popOrGo(
    BuildContext context, {
    Map<String, String> pathParameters = const {},
  }) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(name, pathParameters: pathParameters);
    }
  }
}
