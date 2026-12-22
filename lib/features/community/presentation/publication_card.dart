import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_configuration.dart';
import '../../../app/destinations.dart';
import '../../../theme/app_tokens.dart';
import '../../auth/application/session_controller.dart';
import '../application/publication_providers.dart';
import '../domain/publication.dart';
import 'save_controls.dart';
import 'social_controls.dart';

class PublicationPhoto extends ConsumerWidget {
  const PublicationPhoto(this.project, this.slot, {this.preview, super.key});
  final Publication project;
  final PhotoSlot slot;
  final Uint8List? preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = project.photo(slot);
    final provider = publicationPhotoProvider(key);
    final image = preview == null ? ref.watch(provider) : AsyncData(preview!);
    final label = slot == PhotoSlot.result ? 'Final result' : 'Project cover';
    Widget failed() => Center(
      child: IconButton(
        icon: const Icon(Icons.broken_image_outlined),
        tooltip: 'Retry $label for ${project.title}',
        onPressed: preview == null ? () => ref.invalidate(provider) : null,
      ),
    );
    return ColoredBox(
      color: AppColors.mint,
      child: image.when(
        skipLoadingOnRefresh: false,
        data: (bytes) => Image(
          image: ref.watch(scopedImageProvider(bytes)),
          semanticLabel: '$label for ${project.title}',
          fit: slot == PhotoSlot.thumbnail ? BoxFit.cover : BoxFit.contain,
          errorBuilder: (_, _, _) => failed(),
        ),
        loading: () => Center(
          child: CircularProgressIndicator(semanticsLabel: 'Loading $label'),
        ),
        error: (_, _) => failed(),
      ),
    );
  }
}

class CreatorLine extends StatelessWidget {
  const CreatorLine(this.project, {super.key});
  final Publication project;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 14,
        backgroundColor: AppColors.mint,
        child: Text(
          project.creatorName.characters.first.toUpperCase(),
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: AppColors.primary),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(
          'By ${project.creatorName}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    ],
  );
}

class PublicationCard extends ConsumerWidget {
  const PublicationCard(this.project, {this.feed = false, super.key});
  final bool feed;
  final Publication project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!visiblePublication(ref, project)) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.card,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        focusColor: AppColors.mint,
        onTap: () => context.pushNamed(
          AppRoute.publication.name,
          pathParameters: {'id': project.id},
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (feed)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'View portfolio of ${project.creatorName}',
                      onPressed: () => context.pushNamed(
                        AppRoute.creator.name,
                        pathParameters: {'id': project.creatorId},
                      ),
                      icon: CreatorAvatar(project.creatorName),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'By ${project.creatorName}',
                        style: text.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
            AspectRatio(
              aspectRatio: 1.6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PublicationPhoto(project, PhotoSlot.thumbnail),
                  if (!publicDemo && ref.watch(activeSessionProvider) != null)
                    Positioned(
                      top: AppSpacing.sm,
                      right: AppSpacing.sm,
                      child: SaveButton(project, compact: true),
                    ),
                  Positioned(
                    left: AppSpacing.md,
                    top: AppSpacing.md,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: project.difficulty == 'Easy'
                            ? AppColors.mint
                            : AppColors.warmSurface,
                        borderRadius: AppRadius.pill,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: 5,
                        ),
                        child: Text(
                          project.difficulty,
                          style: text.labelMedium?.copyWith(
                            color: AppColors.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.sm,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${project.category}   ·   ${project.stepCount} ${project.stepCount == 1 ? 'step' : 'steps'}',
                          style: text.labelLarge?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        semanticLabel: 'View tutorial',
                        color: AppColors.primary,
                        size: 19,
                      ),
                    ],
                  ),
                  Text(
                    project.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge,
                  ),
                  if (feed) SocialControls(project) else CreatorLine(project),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
