import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/destinations.dart';
import '../../models/project.dart';
import '../../theme/app_theme.dart';
import '../../widgets/project_artwork.dart';

class ProjectDetailsScreen extends StatelessWidget {
  const ProjectDetailsScreen({
    required this.project,
    this.readOnlyDemo = false,
    super.key,
  });

  final Project project;
  final bool readOnlyDemo;

  void _openForm(BuildContext context, AppRoute route) {
    context.pushNamed(route.name, pathParameters: {'projectId': project.id});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(readOnlyDemo ? 'Demo tutorial' : 'Project tutorial'),
        leading: IconButton(
          onPressed: () => AppRoute.explore.popOrGo(context),
          tooltip: 'Back to gallery',
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          if (!readOnlyDemo)
            IconButton(
              onPressed: () => _openForm(context, AppRoute.editProject),
              tooltip: 'Edit project',
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProjectArtwork(project: project, height: 230),
                  const SizedBox(height: 20),
                  Text(
                    project.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _DetailsTag(
                        icon: Icons.eco_outlined,
                        label: project.difficulty,
                      ),
                      _DetailsTag(
                        icon: Icons.schedule_rounded,
                        label: project.estimatedTime,
                      ),
                      _DetailsTag(
                        icon: Icons.grid_view_rounded,
                        label: project.category,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _SectionHeading(title: 'About this project'),
                  const SizedBox(height: 8),
                  Text(
                    project.description,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 22),
                  _SectionHeading(title: 'Materials'),
                  const SizedBox(height: 10),
                  _ItemChips(
                    items: project.materials,
                    emptyMessage: 'Materials have not been added yet.',
                  ),
                  const SizedBox(height: 20),
                  _SectionHeading(title: 'Tools'),
                  const SizedBox(height: 10),
                  _ItemChips(
                    items: project.tools,
                    emptyMessage: 'No tools listed for this project.',
                  ),
                  const SizedBox(height: 22),
                  _SectionHeading(title: 'Step-by-step instructions'),
                  const SizedBox(height: 12),
                  if (project.steps.isEmpty)
                    Text(
                      'Instructions have not been added yet.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  else
                    ...project.steps.indexed.map(
                      (entry) => _InstructionStep(
                        number: entry.$1 + 1,
                        instruction: entry.$2,
                      ),
                    ),
                  if (!readOnlyDemo) ...[
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            _openForm(context, AppRoute.recreateProject),
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('Recreate project'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(title, style: Theme.of(context).textTheme.titleLarge);
  }
}

class _DetailsTag extends StatelessWidget {
  const _DetailsTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.primary, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemChips extends StatelessWidget {
  const _ItemChips({required this.items, required this.emptyMessage});

  final List<String> items;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(emptyMessage, style: Theme.of(context).textTheme.bodyMedium);
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map(
            (item) => Chip(
              label: Text(item),
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.outline),
              labelStyle: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.text),
            ),
          )
          .toList(),
    );
  }
}

class _InstructionStep extends StatelessWidget {
  const _InstructionStep({required this.number, required this.instruction});

  final int number;
  final String instruction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: AppColors.primary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                instruction,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
