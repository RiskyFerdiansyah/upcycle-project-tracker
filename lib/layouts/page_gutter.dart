import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

enum AppWidth { compact, medium, expanded }

abstract final class AppBreakpoints {
  static const double medium = 600;
  static const double expanded = 840;

  static AppWidth of(double width) => switch (width) {
    < medium => AppWidth.compact,
    < expanded => AppWidth.medium,
    _ => AppWidth.expanded,
  };

  static double gutter(double width) => switch (of(width)) {
    AppWidth.compact => AppSpacing.lg,
    AppWidth.medium || AppWidth.expanded => AppSpacing.xl,
  };
}

/// Applies page gutters to the available width and optionally bounds content.
class PageGutter extends StatelessWidget {
  const PageGutter({required this.child, this.maxWidth, super.key});

  final Widget child;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppBreakpoints.gutter(constraints.maxWidth),
        ),
        child: maxWidth == null
            ? child
            : Align(
                alignment: Alignment.topCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth!),
                  child: child,
                ),
              ),
      ),
    );
  }
}
