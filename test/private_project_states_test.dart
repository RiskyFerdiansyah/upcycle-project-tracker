import 'dart:async';

import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/projects/application/private_project_providers.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/features/projects/domain/project_repository.dart';
import 'package:dart_application/screens/my_projects/private_projects_content.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _confirmed = DatabaseMetadata(
  isFromCache: false,
  hasPendingWrites: false,
);

class _Repository extends Fake implements ProjectRepository {
  final requests = <Completer<DatabasePage<ProjectRecord>>>[];

  @override
  Future<DatabasePage<ProjectRecord>> readMyProjects({
    int limit = 20,
    DatabaseCursor? after,
  }) {
    final request = Completer<DatabasePage<ProjectRecord>>();
    requests.add(request);
    return request.future;
  }
}

void main() {
  testWidgets(
    'My Projects retains its Future and renders all four database states with retry',
    (tester) async {
      final repository = _Repository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            privateProjectRepositoryProvider(
              'owner',
            ).overrideWith((_) async => repository),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: PrivateProjectsContent(accountId: 'owner'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Loading your projects'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      expect(repository.requests, hasLength(1));
      repository.requests[0].completeError(
        const DatabaseFailure(DatabaseIssue.unavailable),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not load your projects'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.text('Loading your projects'), findsOneWidget);
      repository.requests[1].complete(
        DatabasePage(records: [], metadata: _confirmed),
      );
      await tester.pumpAndSettle();
      expect(find.text('No projects yet'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(PrivateProjectsContent)),
      );
      container.invalidate(privateProjectsProvider('owner'));
      await tester.pump();
      final now = DateTime.utc(2026);
      repository.requests[2].complete(
        DatabasePage(
          records: [
            ProjectRecord.fromMap(
              DocumentKey(DatabaseCollection.projects, 'owner~draft'),
              {
                'ownerUid': 'owner',
                'title': 'Synthetic paper planter',
                'description': 'Repurposed paper',
                'origin': 'original',
                'progressStatus': 'not_started',
                'completedSteps': 0,
                'totalSteps': 0,
                'revision': 1,
                'schemaVersion': 1,
                'createdAt': now,
                'updatedAt': now,
              },
            ),
          ],
          metadata: _confirmed,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Synthetic paper planter'), findsOneWidget);
      expect(find.text('Confirmed by the database'), findsOneWidget);

      await tester.tap(find.byTooltip('Refresh projects'));
      await tester.pump();
      expect(find.text('Synthetic paper planter'), findsNothing);
      repository.requests[3].complete(
        DatabasePage(
          records: [],
          metadata: const DatabaseMetadata(
            isFromCache: true,
            hasPendingWrites: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Projects could not be confirmed'), findsOneWidget);
      expect(find.text('No projects yet'), findsNothing);
    },
  );
}
