import 'package:flutter/material.dart';

import '../../layouts/page_gutter.dart';
import '../../app/app_configuration.dart';
import '../../theme/app_tokens.dart';

class OnboardingPageContent {
  const OnboardingPageContent({
    required this.pageIndex,
    required this.title,
    required this.description,
    required this.imageAsset,
  });

  final int pageIndex;
  final String title;
  final String description;
  final String imageAsset;
}

/// Shared onboarding flow and responsive presentation for all intro pages.
class OnboardingTemplate extends StatefulWidget {
  const OnboardingTemplate({
    required this.pages,
    required this.onComplete,
    super.key,
  });

  final List<OnboardingPageContent> pages;
  final VoidCallback onComplete;

  @override
  State<OnboardingTemplate> createState() => _OnboardingTemplateState();
}

class _OnboardingTemplateState extends State<OnboardingTemplate> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentIndex == widget.pages.length - 1) {
      widget.onComplete();
      return;
    }

    final duration = AppInteraction.duration(
      context,
      const Duration(milliseconds: 320),
    );
    if (duration == Duration.zero) {
      _pageController.jumpToPage(_currentIndex + 1);
    } else {
      _pageController.nextPage(duration: duration, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.illustrationWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              children: [
                _OnboardingHeader(onSkip: widget.onComplete),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: widget.pages.length,
                    clipBehavior: Clip.hardEdge,
                    allowImplicitScrolling: true,
                    onPageChanged: (index) =>
                        setState(() => _currentIndex = index),
                    itemBuilder: (context, index) {
                      final page = widget.pages[index];
                      return _OnboardingPage(
                        key: ValueKey(page.pageIndex),
                        content: page,
                      );
                    },
                  ),
                ),
                _OnboardingFooter(
                  pageCount: widget.pages.length,
                  currentIndex: _currentIndex,
                  onNext: _nextPage,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingHeader extends StatelessWidget {
  const _OnboardingHeader({required this.onSkip});

  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: AppSpacing.xxxl,
          height: AppSpacing.xxxl,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: AppRadius.input,
          ),
          child: Icon(
            Icons.recycling_rounded,
            color: theme.colorScheme.onPrimary,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'Upcycle Project Tracker',
            style: theme.textTheme.titleMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        TextButton(
          onPressed: onSkip,
          child: const Text(publicDemo ? 'Explore Demo' : 'Skip'),
        ),
      ],
    );
  }
}

class _OnboardingFooter extends StatelessWidget {
  const _OnboardingFooter({
    required this.pageCount,
    required this.currentIndex,
    required this.onNext,
  });

  final int pageCount;
  final int currentIndex;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Semantics(
          label: 'Page ${currentIndex + 1} of $pageCount',
          liveRegion: true,
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var index = 0; index < pageCount; index++)
                  AnimatedContainer(
                    duration: AppInteraction.duration(
                      context,
                      const Duration(milliseconds: 220),
                    ),
                    margin: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    width: currentIndex == index
                        ? AppSpacing.xl
                        : AppSpacing.sm,
                    height: AppSpacing.sm,
                    decoration: BoxDecoration(
                      color: currentIndex == index
                          ? colors.primary
                          : colors.outline,
                      borderRadius: AppRadius.pill,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              onPressed: onNext,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                currentIndex == pageCount - 1
                    ? (publicDemo ? 'Explore Demo' : 'Get started')
                    : 'Next',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.content, super.key});

  final OnboardingPageContent content;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        const verticalPadding = AppSpacing.lg;
        return SizedBox(
          width: constraints.maxWidth,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: verticalPadding),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 2 * verticalPadding).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OnboardingIllustrationFrame(
                    height: OnboardingIllustrationFrame.heightFor(
                      constraints.maxHeight,
                    ),
                    imageAsset: content.imageAsset,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Semantics(
                    header: true,
                    child: Text(
                      content.title,
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    content.description,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class OnboardingIllustrationFrame extends StatelessWidget {
  const OnboardingIllustrationFrame({
    required this.height,
    required this.imageAsset,
    super.key,
  });

  static const double _heightFactor = 0.52;
  static const double _minHeight = 96;
  static const double _maxHeight = 310;

  static double heightFor(double availableHeight) =>
      (availableHeight * _heightFactor).clamp(_minHeight, _maxHeight);

  final double height;
  final String imageAsset;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Image.asset(
        imageAsset,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
    );
  }
}
