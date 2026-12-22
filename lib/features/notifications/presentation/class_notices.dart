import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../widgets/async_content.dart';
import '../../community/presentation/social_controls.dart';
import '../../education/application/education_providers.dart';
import '../../education/domain/classroom.dart';
import '../../education/presentation/assignment_form.dart';
import '../../education/presentation/forms.dart';

class ClassNotices extends ConsumerStatefulWidget {
  const ClassNotices(this.role, {super.key});
  final ClassRole role;

  @override
  ConsumerState<ClassNotices> createState() => _ClassNoticesState();
}

class _ClassNoticesState extends ConsumerState<ClassNotices>
    with EducationAction<ClassNotices> {
  final cursors = <String?>[null];

  Future<void> open(ClassNotice notice, {required bool navigate}) async {
    final role = widget.role;
    await perform((repo) => repo.readNotice(role, notice.id), (_) {
      if (navigate) {
        context.pushNamed(
          (role == ClassRole.student
                  ? AppRoute.learningAssignment
                  : AppRoute.teachingAssignment)
              .name,
          pathParameters: {'id': notice.classId, 'aid': notice.assignmentId},
        );
      }
    });
    // A denied tap can indicate access loss since this page was loaded.
    if (mounted) ref.invalidate(classNoticesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final provider = classNoticesProvider((
      role: widget.role,
      after: cursors.last,
    ));
    final learning = widget.role == ClassRole.student;
    return ListView(
      key: ValueKey(cursors.last),
      children: [
        feedback,
        ...ref
            .watch(provider)
            .when<List<Widget>>(
              skipLoadingOnRefresh: false,
              skipLoadingOnReload: false,
              loading: () => [
                AsyncContent.loading(message: 'Loading notifications'),
              ],
              error: (e, _) => [
                AsyncContent.error(
                  title: 'Notifications unavailable',
                  message: educationError(e),
                  onRetry: () {
                    setState(() {
                      cursors
                        ..clear()
                        ..add(null);
                      error = null;
                    });
                    ref.invalidate(provider);
                  },
                ),
              ],
              data: (page) => [
                if (page.rows.isEmpty)
                  AsyncContent.empty(
                    title: 'No updates here',
                    message: learning
                        ? 'Reviews of your submissions will appear here.'
                        : 'New class submissions will appear here.',
                  ),
                for (final n in page.rows)
                  Card(
                    child: ListTile(
                      title: Text(
                        learning
                            ? 'Your submission was reviewed'
                            : 'New assignment submission',
                        style: TextStyle(
                          fontWeight: n.read
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        '${utcMinute(n.createdAt)} UTC\nOpen assignment',
                      ),
                      trailing: n.read
                          ? const Icon(Icons.done_all, semanticLabel: 'Read')
                          : IconButton(
                              tooltip: 'Mark as read',
                              onPressed: busy
                                  ? null
                                  : () => open(n, navigate: false),
                              icon: const Icon(Icons.done),
                            ),
                      onTap: busy ? null : () => open(n, navigate: true),
                    ),
                  ),
                PageButtons(
                  back: cursors.length == 1 || busy
                      ? null
                      : () => setState(() => cursors.removeLast()),
                  next: page.next == null || busy
                      ? null
                      : () => setState(() => cursors.add(page.next)),
                ),
              ],
            ),
      ],
    );
  }
}
