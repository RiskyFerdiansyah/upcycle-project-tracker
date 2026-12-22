import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/app_tokens.dart';
import '../domain/analytics.dart';

class ActivityBreakdown extends StatelessWidget {
  const ActivityBreakdown(this.report, {super.key});
  final AnalyticsReport report;

  String _gap(String? reason) => switch (reason) {
    'overflow' => 'More than 200 events in this history',
    'uncovered_window' => 'Enrollment coverage is missing',
    'late_commit' => 'Recorded after the cutoff',
    'missing_signal' => 'Signal missing',
    _ => 'Source validation failed',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final single = report.current != null;
    final scale = signals.keys
        .map((key) => report.total(key) ?? 0)
        .fold<int>(1, math.max);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Observed activity', style: text.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              single
                  ? 'Recorded events by type. A zero means no event was recorded.'
                  : 'Recorded events by type. Each total includes only learners with coverage for that activity.',
            ),
            const SizedBox(height: AppSpacing.md),
            for (final item in signals.entries) ...[
              Builder(
                builder: (context) {
                  final value = report.total(item.key);
                  final coverage = single
                      ? (value == null
                            ? _gap(report.learners.single.coverage[item.key])
                            : '')
                      : '${report.covered(item.key)} of ${report.size} learners covered';
                  final count = value?.toString() ?? 'Unavailable';
                  return Semantics(
                    label: '${item.value}, $count. $coverage',
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: AppSpacing.sm,
                          children: [
                            Text(item.value, style: text.titleSmall),
                            Text(
                              count,
                              style: text.titleSmall?.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        if (value != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          ClipRRect(
                            borderRadius: AppRadius.pill,
                            child: LinearProgressIndicator(
                              value: value / scale,
                              minHeight: 6,
                              color: AppColors.primary,
                              backgroundColor: AppColors.mint,
                            ),
                          ),
                        ],
                        if (coverage.isNotEmpty)
                          Text(coverage, style: text.bodySmall),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            const Text(
              'Attendance counts roster decisions, including absences. Transfers do not prove reading. Submissions can include revisions. Account logins are excluded.',
            ),
          ],
        ),
      ),
    );
  }
}

class ReviewGuide extends StatelessWidget {
  const ReviewGuide(this.learner, {super.key});
  final LearnerActivity learner;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final prompt = !learner.complete
        ? 'Check the observation period and missing records before interpreting activity. Ask about access privately.'
        : learner.recorded == 0
        ? 'Check whether work was available during this period. Ask privately whether the learner could access it.'
        : 'Review which tasks were offered and ask the learner what helped or got in the way.';
    return Card(
      color: AppColors.warmSurface,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Plan a check-in', style: text.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(prompt),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Quiz starts and completions can fall in different periods. Use these observations for a conversation. Never grade or penalize a learner from counts.',
            ),
          ],
        ),
      ),
    );
  }
}
