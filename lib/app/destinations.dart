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
  saved('/community/saved'),
  creator('/community/creators/:id'),
  discussion('/community/discussion/:id/:version'),
  following('/community/following'),
  notifications('/community/notifications'),
  review('/community/review'),
  publication('/community/publications/:id'),
  demoGallery('/community/demo'),
  projects('/community/projects'),
  profile('/profile'),
  accountDetails('/profile/account'),
  settings('/profile/settings'),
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
  learningClass('/education/student/classes/:id'),
  teachingClass('/education/educator/classes/:id'),
  teachingAnalytics('/education/educator/classes/:id/analytics'),
  learningActivity('/education/student/classes/:id/activities/:section'),
  teachingActivity('/education/educator/classes/:id/activities/:section'),
  learningAssignments('/education/student/classes/:id/assignments'),
  teachingAssignments('/education/educator/classes/:id/assignments'),
  learningAssignment('/education/student/classes/:id/assignments/:aid'),
  teachingAssignment('/education/educator/classes/:id/assignments/:aid'),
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
