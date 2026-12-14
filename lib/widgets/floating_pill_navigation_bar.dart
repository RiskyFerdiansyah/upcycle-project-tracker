import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../layouts/page_gutter.dart';
import '../theme/app_tokens.dart';

class FloatingPillNavigationBar extends StatelessWidget {
  const FloatingPillNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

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
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: PageGutter(
        maxWidth: AppSize.navigationWidth,
        child: Material(
          color: colors.surface,
          elevation: AppElevation.overlay,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.pill,
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Row(
              children: [
                for (var index = 0; index < _destinations.length; index++)
                  Expanded(
                    child: _PillDestination(
                      label: _destinations[index].label,
                      icon: selectedIndex == index
                          ? _destinations[index].selected
                          : _destinations[index].icon,
                      selected: selectedIndex == index,
                      onPressed: () => onDestinationSelected(index),
                    ),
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
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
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
            minimumSize: const Size(AppSize.tapTarget, 0),
            foregroundColor: selected
                ? colors.primary
                : colors.onSurfaceVariant,
            backgroundColor: selected ? colors.primaryContainer : null,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            shape: const StadiumBorder(),
            textStyle: theme.textTheme.labelMedium,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: AppSize.icon),
              Text(label, textAlign: TextAlign.center),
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
