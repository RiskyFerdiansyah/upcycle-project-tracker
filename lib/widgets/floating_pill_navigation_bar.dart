import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../layouts/page_gutter.dart';
import '../theme/app_tokens.dart';

typedef PillItem = ({String label, IconData icon, IconData selected});

class FloatingPillNavigationBar extends StatelessWidget {
  const FloatingPillNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.destinations = _destinations,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<PillItem> destinations;

  static const _destinations = [
    (label: 'Home', icon: Icons.home_outlined, selected: Icons.home_rounded),
    (
      label: 'Explore',
      icon: Icons.search_rounded,
      selected: Icons.explore_rounded,
    ),
    (
      label: 'My Projects',
      icon: Icons.folder_open_outlined,
      selected: Icons.folder_rounded,
    ),
    (
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      selected: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final labelSize = MediaQuery.textScalerOf(context).scale(12);
    final inline = width >= AppBreakpoints.expanded && labelSize <= 14;
    final split =
        width < AppBreakpoints.medium &&
        labelSize > 15 &&
        destinations.length == 4;
    final columns = split ? 2 : destinations.length;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: PageGutter(
        maxWidth: inline
            ? AppSize.expandedNavigationWidth
            : AppSize.navigationWidth,
        child: Material(
          color: colors.surface,
          elevation: AppElevation.overlay,
          shape: RoundedRectangleBorder(
            borderRadius: split ? AppRadius.card : AppRadius.pill,
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (
                  var start = 0;
                  start < destinations.length;
                  start += columns
                )
                  Row(
                    children: [
                      for (var index = start; index < start + columns; index++)
                        Expanded(
                          child: _PillDestination(
                            inline: inline,
                            label: destinations[index].label,
                            icon: selectedIndex == index
                                ? destinations[index].selected
                                : destinations[index].icon,
                            selected: selectedIndex == index,
                            onPressed: () => onDestinationSelected(index),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PillDestination extends StatelessWidget {
  const _PillDestination({
    required this.inline,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool inline;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return MergeSemantics(
      child: Semantics(
        role: SemanticsRole.tab,
        selected: selected,
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            minimumSize: const Size.square(AppSize.tapTarget),
            foregroundColor: selected
                ? colors.primary
                : colors.onSurfaceVariant,
            backgroundColor: selected ? colors.primaryContainer : null,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            shape: const StadiumBorder(),
            textStyle: inline
                ? theme.textTheme.labelLarge
                : theme.textTheme.labelMedium,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (inline)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: AppSpacing.sm,
                  children: [
                    Icon(icon, size: AppSize.icon),
                    Flexible(child: Text(label, textAlign: TextAlign.center)),
                  ],
                )
              else ...[
                Icon(icon, size: AppSize.icon),
                Text(label, textAlign: TextAlign.center),
              ],
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: AppSpacing.lg,
                height: AppSpacing.xs,
                child: selected
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: AppRadius.pill,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
