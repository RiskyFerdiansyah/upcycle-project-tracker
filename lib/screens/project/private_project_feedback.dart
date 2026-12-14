import 'package:flutter/material.dart';

import '../../core/database/database_types.dart';
import '../../features/projects/domain/project_record.dart';

String projectFailureMessage(Object error) => switch (error) {
  DatabaseFailure(issue: DatabaseIssue.invalidArgument) =>
    'Check the project information and try again.',
  DatabaseFailure(issue: DatabaseIssue.notFound) =>
    'This project no longer exists.',
  DatabaseFailure(issue: DatabaseIssue.alreadyExists) =>
    'This save already created a draft. Open My Projects to review it.',
  DatabaseFailure(issue: DatabaseIssue.conflict) =>
    'This project changed since you opened it. Reload the latest version before trying again.',
  DatabaseFailure(issue: DatabaseIssue.permissionDenied) =>
    'Your account does not have access to this project or operation.',
  DatabaseFailure(
    issue: DatabaseIssue.unauthenticated || DatabaseIssue.accountChanged,
  ) =>
    'Your session changed. Sign in to access your private projects.',
  DatabaseFailure(issue: DatabaseIssue.unavailable) =>
    'The database is unavailable. Check your connection and retry.',
  DatabaseFailure(issue: DatabaseIssue.emptyChecklist) =>
    'Add a required tutorial step before completing this project.',
  DatabaseFailure(issue: DatabaseIssue.incompleteChecklist) =>
    'Check off every required step before completing this project.',
  DatabaseFailure(issue: DatabaseIssue.failedPrecondition) =>
    'The database cannot complete this request. Try again after the service recovers.',
  _ => 'The project request could not be completed. Try again.',
};

String unconfirmedProjectMessage(DatabaseMetadata metadata) =>
    metadata.hasPendingWrites
    ? 'The database is still confirming changes. Retry to check the current records.'
    : 'Only a cached result is available. Connect to the database and retry.';

String projectTitle(ProjectRecord project) =>
    project.title.trim().isEmpty ? 'Untitled project' : project.title;

String projectProgressLabel(ProjectRecord project) =>
    switch (project.progress) {
      ProjectProgress.notStarted => 'Not started',
      ProjectProgress.inProgress => 'In progress',
      ProjectProgress.completed => 'Completed',
    };

class ProjectProgressSummary extends StatelessWidget {
  const ProjectProgressSummary({required this.project, super.key});

  final ProjectRecord project;

  @override
  Widget build(BuildContext context) {
    final status = projectProgressLabel(project);
    final required =
        '${project.completedSteps} of ${project.totalSteps} required steps';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$status · $required'),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: project.fractionComplete,
          semanticsLabel: 'Required checklist progress',
        ),
      ],
    );
  }
}

Widget projectStatus(Widget content) =>
    Center(child: SingleChildScrollView(child: content));
