import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

typedef AsyncContentAction = ({String label, VoidCallback onPressed});

/// Presents a caller-owned async state. The caller controls loading and retry.
class AsyncContent extends StatelessWidget {
  AsyncContent.loading({String message = 'Loading', super.key})
    : _content = _LoadingContent(message);

  AsyncContent.error({
    required String message,
    required VoidCallback onRetry,
    String title = 'Something went wrong',
    super.key,
  }) : _content = _MessageContent(
         icon: Icons.error_outline_rounded,
         title: title,
         message: message,
         isError: true,
         action: (label: 'Retry', onPressed: onRetry),
       );

  AsyncContent.empty({
    required String title,
    required String message,
    IconData icon = Icons.inbox_outlined,
    AsyncContentAction? action,
    super.key,
  }) : _content = _MessageContent(
         icon: icon,
         title: title,
         message: message,
         action: action,
       );

  const AsyncContent.data(this._content, {super.key});

  final Widget _content;

  @override
  Widget build(BuildContext context) => _content;
}

class _LoadingContent extends StatelessWidget {
  const _LoadingContent(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Semantics(
        liveRegion: true,
        label: message,
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: AppSize.statusIcon,
              child: MediaQuery.disableAnimationsOf(context)
                  ? Icon(
                      Icons.hourglass_empty_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    )
                  : const CircularProgressIndicator(),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _MessageContent extends StatelessWidget {
  const _MessageContent({
    required this.icon,
    required this.title,
    required this.message,
    this.isError = false,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool isError;
  final AsyncContentAction? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final action = this.action;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: isError ? colors.errorContainer : colors.primaryContainer,
              borderRadius: AppRadius.card,
            ),
            child: Icon(
              icon,
              size: AppSize.statusIcon,
              color: isError ? colors.onErrorContainer : colors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            container: true,
            liveRegion: true,
            child: Column(
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: action.onPressed,
              child: Text(action.label, textAlign: TextAlign.center),
            ),
          ],
        ],
      ),
    );
  }
}
