import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../application/education_providers.dart';
import '../domain/analytics.dart';
import 'dashboard.dart';
import 'forms.dart';
import 'activity_breakdown.dart';

String _time(DateTime t) =>
    '${t.toIso8601String().split('.').first.replaceFirst('T', ' ')} UTC';
String _summary(LearnerActivity row) {
  if (!row.complete) {
    return '${row.covered} of 7 signals covered · ${row.availability.title}';
  }
  if (row.recorded == 0) return 'No recorded activity · 7 of 7 signals covered';
  return '${row.recorded} recorded ${row.recorded == 1 ? 'event' : 'events'} · 7 of 7 signals covered';
}

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen(this.classId, {super.key});
  final String classId;
  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsState();
}

class _AnalyticsState extends ConsumerState<AnalyticsScreen> {
  String? member;
  final pages = <String?>[null];
  void select(String? id) => setState(() {
    member = id;
    pages.removeRange(1, pages.length);
  });

  @override
  Widget build(BuildContext context) {
    final query = (id: widget.classId, memberId: member, cursor: pages.last);
    final provider = analyticsProvider(query);
    final state = ref.watch(provider);
    final single = member != null;
    return PopScope(
      canPop: !single,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && single) select(null);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(
            onPressed: () =>
                single ? select(null) : AppRoute.teaching.popOrGo(context),
          ),
          title: Text(single ? 'Learner activity' : 'Class analytics'),
          actions: [
            IconButton(
              tooltip: 'Refresh analytics',
              icon: const Icon(Icons.refresh),
              onPressed: state.isLoading
                  ? null
                  : () => ref.invalidate(provider),
            ),
          ],
        ),
        body: SafeArea(
          child: PageGutter(
            maxWidth: AppSize.listWidth,
            child: ListView(
              key: ValueKey(query),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              children: [
                state.when(
                  skipLoadingOnRefresh: false,
                  skipLoadingOnReload: false,
                  loading: () => AsyncContent.loading(
                    message: single
                        ? 'Checking activity and coverage'
                        : 'Loading class activity',
                  ),
                  error: (e, _) => AsyncContent.error(
                    title: 'Analytics unavailable',
                    message: educationError(e),
                    onRetry: () => ref.invalidate(provider),
                  ),
                  data: (report) => _Report(
                    report,
                    select: select,
                    previous: pages.length > 1
                        ? () => setState(() => pages.removeLast())
                        : null,
                    next: report.next == null
                        ? null
                        : () => setState(() => pages.add(report.next)),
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

class _Report extends StatelessWidget {
  const _Report(this.report, {required this.select, this.previous, this.next});
  final AnalyticsReport report;
  final ValueChanged<String?> select;
  final VoidCallback? previous, next;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    final current = report.current;
    final learner = current == null ? null : report.learners.single;
    final size = report.size;
    final zero = report.learners
        .where((r) => r.complete && r.recorded == 0)
        .length;
    if (report.learners.isEmpty) {
      return AsyncContent.empty(
        title: size == 0 ? 'No enrolled learners' : 'Class summary unavailable',
        message: size == 0
            ? '${report.name} has no active learners to review.'
            : 'This local view supports up to 200 active learners. No partial totals are shown.',
      );
    }
    final earliest = report.learners
        .map((r) => r.start)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: AppColors.mint,
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Synthetic data · Teaching only',
                  style: style.labelLarge?.copyWith(color: AppColors.primary),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(learner?.name ?? report.name, style: style.headlineSmall),
                if (learner != null)
                  Text(report.name, style: style.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  learner == null
                      ? '${report.complete} of $size learners with full coverage'
                      : _summary(learner),
                  style: style.titleMedium,
                ),
                if (learner == null) ...[
                  Text('$zero with no recorded activity and full coverage'),
                  Text('${size - report.complete} with incomplete coverage'),
                ],
                const Divider(height: AppSpacing.xl),
                Text(
                  learner == null
                      ? 'Each learner since enrollment · Earliest start'
                      : 'From enrollment',
                  style: style.labelLarge,
                ),
                Text(_time(earliest)),
                Text('Until ${_time(report.end)} (exclusive)'),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ActivityBreakdown(report),
        const SizedBox(height: AppSpacing.md),
        if (learner == null) ...[
          Text('Learners', style: style.titleLarge),
          const Text(
            'Choose a learner to review their activity and data checks. Predictions are disabled.',
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final row in report.learners)
            Card(
              child: ListTile(
                title: Text(row.name),
                subtitle: Text(_summary(row)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => select(row.id),
              ),
            ),
        ] else if (current != null) ...[
          ReviewGuide(learner),
          const SizedBox(height: AppSpacing.md),
          Text('Model availability', style: style.titleLarge),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(current.title, style: style.titleMedium),
                  Text(current.detail),
                  const Text('Predictions are disabled.'),
                  const SizedBox(height: AppSpacing.sm),
                  Text('Candidate · $candidateVersion', style: style.bodySmall),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Saved checks', style: style.titleLarge),
          const Text(
            'Times show when each check was recorded. No predictions were made.',
          ),
          if (report.checks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text('No saved checks yet.'),
            ),
          for (final c in report.checks)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.outcome.title, style: style.titleMedium),
                    Text(c.outcome.detail),
                    Text(
                      'From ${_time(c.start)}\nUntil ${_time(c.end)} (exclusive)\nRecorded ${_time(c.created)}',
                    ),
                    Text(candidateVersion, style: style.bodySmall),
                  ],
                ),
              ),
            ),
          PageControls(previous: previous, next: next),
          TextButton.icon(
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back to class analytics'),
            onPressed: () => select(null),
          ),
        ],
      ],
    );
  }
}
