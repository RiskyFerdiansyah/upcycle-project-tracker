import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_configuration.dart';
import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../../auth/application/session_controller.dart';
import '../application/publication_providers.dart';
import '../application/social_providers.dart';
import '../domain/publication.dart';
import 'publication_card.dart';
import 'recreate_button.dart';
import 'save_controls.dart';
import 'social_controls.dart';

class PublicationScreen extends ConsumerWidget {
  const PublicationScreen(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = publicationDetailProvider(id);
    void refresh() {
      ref.invalidate(provider);
      ref.invalidate(socialStateProvider);
      ref.invalidate(activeVersionProvider(id));
      ref.invalidate(publicationPhotoProvider);
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => AppRoute.explore.popOrGo(context)),
        title: const Text('Community tutorial'),
        actions: [
          IconButton(
            onPressed: refresh,
            tooltip: 'Refresh tutorial',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.workspaceWidth,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
            children: [
              ref
                  .watch(provider)
                  .when(
                    skipLoadingOnRefresh: false,
                    loading: () =>
                        AsyncContent.loading(message: 'Loading tutorial'),
                    error: (_, _) => AsyncContent.error(
                      message:
                          'Could not load the tutorial. Check your connection.',
                      onRetry: refresh,
                    ),
                    data: (tutorial) =>
                        tutorial == null ||
                            !visiblePublication(ref, tutorial.project)
                        ? AsyncContent.empty(
                            title: 'Tutorial unavailable',
                            message: 'It may have been archived or replaced.',
                            action: (
                              label: 'Back to discovery',
                              onPressed: () =>
                                  AppRoute.explore.popOrGo(context),
                            ),
                          )
                        : TutorialBody(tutorial: tutorial),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class TutorialBody extends StatelessWidget {
  const TutorialBody({required this.tutorial, this.preview, super.key});
  final PublishedTutorial tutorial;
  final PublicationPreview? preview;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final project = tutorial.project;
    Widget photo(PhotoSlot slot) => ClipRRect(
      borderRadius: AppRadius.card,
      child: AspectRatio(
        aspectRatio: 2.29,
        child: PublicationPhoto(
          project,
          slot,
          preview: slot == PhotoSlot.cover ? preview?.cover : preview?.result,
        ),
      ),
    );
    Widget heading(String label, {bool page = false}) => Semantics(
      header: true,
      child: Text(label, style: page ? text.headlineSmall : text.titleLarge),
    );
    final steps = tutorial.steps;
    final introduction = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        photo(PhotoSlot.cover),
        heading(project.title, page: true),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                borderRadius: AppRadius.input,
                color: AppColors.mint,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Text(project.difficulty, style: text.labelLarge),
              ),
            ),
            Text(project.category, style: text.labelLarge),
            Text(
              '${steps.length} ${steps.length == 1 ? 'step' : 'steps'}',
              style: text.labelLarge,
            ),
            Text('Version ${project.version}', style: text.bodySmall),
          ],
        ),
        if (!publicDemo && preview == null)
          Consumer(
            builder: (_, ref, _) => ref.watch(activeSessionProvider) == null
                ? CreatorLine(project)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CreatorIdentity(project),
                      SocialControls(project, reporting: true),
                    ],
                  ),
          )
        else
          CreatorLine(project),
        if (!publicDemo && preview == null)
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              RecreateButton(project),
              SaveButton(project),
              OrganizeButton(project),
            ],
          ),
        Text(tutorial.description, style: text.bodyLarge),
        Text(
          publicDemo
              ? 'Illustrative project and creator'
              : 'Synthetic project for local review',
          style: text.bodySmall,
        ),
      ],
    );
    final result = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [heading('Final result'), photo(PhotoSlot.result)],
    );
    final instructions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        Card(
          margin: EdgeInsets.zero,
          elevation: AppElevation.flat,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                heading('Materials'),
                for (final m in tutorial.materials)
                  MergeSemantics(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.sm,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(m.name, style: text.bodyLarge),
                        ),
                        Flexible(
                          flex: 2,
                          child: Align(
                            alignment: AlignmentDirectional.topEnd,
                            child: Text(
                              '${m.quantity} ${m.unit}',
                              style: text.bodyMedium,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const Divider(),
                heading('Tools'),
                Text(
                  tutorial.tools.isEmpty
                      ? 'No tools listed'
                      : tutorial.tools.join('  ·  '),
                  style: text.bodyLarge,
                ),
              ],
            ),
          ),
        ),
        heading('Step by step'),
        for (final (index, step) in steps.indexed)
          _TutorialStep(step, index + 1, steps.length),
      ],
    );
    return LayoutBuilder(
      builder: (context, size) =>
          size.maxWidth >= AppBreakpoints.expanded &&
              MediaQuery.textScalerOf(context).scale(16) <= 22
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xxl,
              children: [
                Expanded(
                  child: Column(
                    spacing: AppSpacing.xl,
                    children: [introduction, result],
                  ),
                ),
                Expanded(child: instructions),
              ],
            )
          : Column(
              spacing: AppSpacing.xl,
              children: [introduction, instructions, result],
            ),
    );
  }
}

class _TutorialStep extends StatelessWidget {
  const _TutorialStep(this.step, this.number, this.total);
  final TutorialItem step;
  final int number;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final title = step.required ? step.title : '${step.title} (optional)';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.md,
      children: [
        ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: AppRadius.pill,
            ),
            child: Text(
              '$number',
              style: text.titleMedium?.copyWith(color: AppColors.surface),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: text.titleMedium,
                  semanticsLabel: 'Step $number of $total. $title',
                ),
              ),
              Text(step.instruction, style: text.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }
}
