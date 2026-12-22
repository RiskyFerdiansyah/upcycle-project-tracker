import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../screens/profile/user_profile_screen.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../../../widgets/floating_pill_navigation_bar.dart';
import '../application/education_providers.dart';
import '../domain/classroom.dart';
import 'forms.dart';

class EducationDashboard extends ConsumerStatefulWidget {
  const EducationDashboard(this.role, {super.key});
  final ClassRole role;
  @override
  ConsumerState<EducationDashboard> createState() => _DashboardState();
}

class _DashboardState extends ConsumerState<EducationDashboard> {
  int tab = 0;
  bool creating = false;
  final pages = <String?>[null];
  bool get teaching => widget.role == ClassRole.educator;
  void open(String id) => context.pushNamed(
    (teaching ? AppRoute.teachingClass : AppRoute.learningClass).name,
    pathParameters: {'id': id},
    extra: teaching ? null : newRequestId(),
  );

  @override
  Widget build(BuildContext context) {
    final query = classesProvider((role: widget.role, after: pages.last));
    final title = teaching ? 'Teaching' : 'Learning';
    final tabs = [
      (label: 'Home', icon: Icons.home_outlined, selected: Icons.home),
      (label: 'Classes', icon: Icons.school_outlined, selected: Icons.school),
      if (teaching)
        (
          label: 'Analytics',
          icon: Icons.insights_outlined,
          selected: Icons.insights,
        )
      else
        (
          label: 'Tasks',
          icon: Icons.checklist_outlined,
          selected: Icons.checklist,
        ),
      (label: 'Profile', icon: Icons.person_outline, selected: Icons.person),
    ];
    if (creating) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Create class'),
          leading: BackButton(
            onPressed: () => setState(() => creating = false),
          ),
        ),
        body: SafeArea(
          child: PageGutter(
            maxWidth: AppSize.formWidth,
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              children: [
                ClassForm(
                  onSaved: (id) {
                    setState(() => creating = false);
                    open(id);
                  },
                  onCancel: () => setState(() => creating = false),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.pushNamed(
              AppRoute.notifications.name,
              queryParameters: {'group': widget.role.name},
            ),
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            tooltip: 'Switch workspace',
            onPressed: () => context.pushNamed(AppRoute.workspaces.name),
            icon: const Icon(Icons.swap_horiz),
          ),
        ],
      ),
      bottomNavigationBar: FloatingPillNavigationBar(
        selectedIndex: tab,
        destinations: tabs,
        onDestinationSelected: (i) => setState(() {
          tab = i;
          pages.removeRange(1, pages.length);
        }),
      ),
      body: tab == 3
          ? const UserProfileContent()
          : SafeArea(
              child: PageGutter(
                maxWidth: AppSize.workspaceWidth,
                child: ListView(
                  key: ValueKey((tab, pages.last)),
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              tab == 0
                                  ? 'Education workspace'
                                  : tab == 2
                                  ? teaching
                                        ? 'Class analytics'
                                        : 'Tasks by class'
                                  : 'My classes',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh classes',
                          onPressed: () => ref.invalidate(query),
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (tab == 2 && teaching)
                      const Text(
                        'Choose an active class to review recorded activity. Synthetic data only. Predictions are disabled.',
                      )
                    else
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FilledButton.icon(
                          icon: Icon(
                            teaching ? Icons.add : Icons.vpn_key_outlined,
                          ),
                          onPressed: () => teaching
                              ? setState(() => creating = true)
                              : context.pushNamed(
                                  AppRoute.educationAccess.name,
                                ),
                          label: Text(
                            teaching ? 'Create class' : 'Join another class',
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    ref
                        .watch(query)
                        .when(
                          skipLoadingOnReload: false,
                          skipLoadingOnRefresh: false,
                          loading: () =>
                              AsyncContent.loading(message: 'Loading classes'),
                          error: (e, _) => AsyncContent.error(
                            message: educationError(e),
                            onRetry: () => ref.invalidate(query),
                          ),
                          data: (page) {
                            final rows = page.rows;
                            final active = rows
                                .where((r) => !r.archived)
                                .length;
                            final learners = rows.fold<int>(
                              0,
                              (n, r) => n + (r.studentCount ?? 0),
                            );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (rows.isEmpty)
                                  AsyncContent.empty(
                                    title: 'No classes yet',
                                    message: teaching
                                        ? 'Create your first class to invite students.'
                                        : 'Join a class with a code or invitation.',
                                  )
                                else ...[
                                  Text(
                                    [
                                      '$active active',
                                      '${rows.length - active} archived',
                                      if (teaching) '$learners enrolled',
                                    ].join('  •  '),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  if (pages.length > 1 || page.next != null)
                                    Text('Showing page ${pages.length} totals'),
                                  const SizedBox(height: AppSpacing.sm),
                                  _classes(rows),
                                ],
                                PageControls(
                                  previous: pages.length > 1
                                      ? () => setState(() => pages.removeLast())
                                      : null,
                                  next: page.next == null
                                      ? null
                                      : () => setState(
                                          () => pages.add(page.next),
                                        ),
                                ),
                              ],
                            );
                          },
                        ),
                    const SizedBox(height: AppSpacing.lg),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () =>
                              context.goNamed(AppRoute.explore.name),
                          child: const Text('Community Gallery'),
                        ),
                        TextButton(
                          onPressed: () =>
                              context.pushNamed(AppRoute.accountDetails.name),
                          child: const Text('Account details'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _classes(List<Classroom> rows) => LayoutBuilder(
    builder: (context, bounds) {
      final pairs =
          rows.length > 1 &&
          bounds.maxWidth >= AppBreakpoints.expanded &&
          MediaQuery.textScalerOf(context).scale(16) <= 22;
      final width = pairs
          ? (bounds.maxWidth - AppSpacing.lg) / 2
          : bounds.maxWidth.clamp(0.0, AppSize.listWidth);
      return Wrap(
        spacing: AppSpacing.lg,
        children: [
          for (final room in rows)
            SizedBox(
              width: width,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: tab == 2 && teaching && room.archived
                      ? null
                      : () => tab == 2
                            ? context.pushNamed(
                                (teaching
                                        ? AppRoute.teachingAnalytics
                                        : AppRoute.learningAssignments)
                                    .name,
                                pathParameters: {'id': room.id},
                              )
                            : open(room.id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (tab == 0)
                        Image.asset(
                          'assets/images/demo/${room.fields.coverPath}-cover.jpg',
                          height: 120,
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                        ),
                      ListTile(
                        title: Text(
                          room.fields.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        subtitle: Text(
                          '${room.fields.institution} · ${room.fields.academicPeriod}\n${room.archived ? "Archived" : "Active"}${teaching ? " · ${room.studentCount} enrolled" : ""}',
                        ),
                        trailing: tab == 2 && teaching && room.archived
                            ? null
                            : const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class PageControls extends StatelessWidget {
  const PageControls({required this.previous, required this.next, super.key});
  final VoidCallback? previous, next;
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    children: [
      if (previous != null)
        TextButton(onPressed: previous, child: const Text('Previous page')),
      if (next != null)
        TextButton(onPressed: next, child: const Text('Next page')),
    ],
  );
}
