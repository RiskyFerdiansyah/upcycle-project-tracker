import 'package:flutter/material.dart';

import '../app/app_configuration.dart';
import '../models/project.dart';
import '../theme/app_tokens.dart';

class ProjectCard extends StatelessWidget {
  const ProjectCard({
    required this.project,
    this.onTap,
    this.showStatus = false,
    this.onStatusChanged,
    super.key,
  });

  final Project project;
  final VoidCallback? onTap;
  final bool showStatus;
  final ValueChanged<String>? onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: AppSpacing.xxxl,
                height: AppSpacing.xxxl,
                decoration: BoxDecoration(
                  color: project.iconBackground,
                  borderRadius: AppRadius.input,
                ),
                child: Icon(project.icon, color: colors.primary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(project.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      project.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${project.category} · ${project.difficulty}',
                          style: theme.textTheme.bodySmall,
                        ),
                        _ProjectTag(
                          icon: showStatus
                              ? _statusIcon(project.status)
                              : Icons.schedule_rounded,
                          label: showStatus
                              ? project.status
                              : project.estimatedTime,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              if (onStatusChanged == null)
                Icon(
                  publicDemo
                      ? Icons.chevron_right_rounded
                      : Icons.favorite_border_rounded,
                  color: colors.primary,
                  size: AppSpacing.lg,
                )
              else
                PopupMenuButton<String>(
                  tooltip: 'Update project status',
                  onSelected: onStatusChanged,
                  itemBuilder: (context) =>
                      [ProjectStatus.notStarted, ProjectStatus.inProgress]
                          .map(
                            (status) => PopupMenuItem<String>(
                              value: status,
                              child: Text(status),
                            ),
                          )
                          .toList(),
                  icon: const Icon(Icons.more_vert_rounded),
                ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _statusIcon(String status) => switch (status) {
    ProjectStatus.completed => Icons.check_circle_outline_rounded,
    ProjectStatus.inProgress => Icons.autorenew_rounded,
    _ => Icons.radio_button_unchecked_rounded,
  };
}

class _ProjectTag extends StatelessWidget {
  const _ProjectTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: AppRadius.input,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppSpacing.lg, color: colors.primary),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
