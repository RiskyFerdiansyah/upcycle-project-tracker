import 'package:dart_application/core/firebase/firebase_services.dart';
import 'package:dart_application/features/projects/domain/project_structure.dart';
import 'package:dart_application/screens/project/project_structure_editor.dart';
import 'package:dart_application/screens/project/private_project_screen.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('wide editor exposes entry actions next to project details', (
    tester,
  ) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpWidget(
      ProviderScope(
        // This layout-only fixture has no signed-in Firebase session.
        overrides: [firebaseServicesProvider.overrideWith((_) async => null)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const PrivateProjectForm(accountId: 'owner'),
        ),
      ),
    );
    final material = find.text('Add material');
    expect(material.hitTestable(), findsOneWidget);
    expect(find.text('Add tool').hitTestable(), findsOneWidget);
    expect(find.text('Add step').hitTestable(), findsOneWidget);
    expect(
      tester.getCenter(material).dx,
      greaterThan(tester.getCenter(find.text('Project details')).dx),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'material units include common choices and validate custom units',
    (tester) async {
      var content = ProjectStructure.empty;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => SingleChildScrollView(
                child: ProjectStructureEditor(
                  content: content,
                  enabled: true,
                  onChanged: (updated) => setState(() => content = updated),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Add material'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Reclaimed fabric',
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('sheets'), findsOneWidget);
      await tester.ensureVisible(find.text('Custom unit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom unit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save entry'));
      await tester.pumpAndSettle();
      expect(find.text('Enter unit.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).last, 'offcut bundle');
      await tester.tap(find.text('Save entry'));
      await tester.pumpAndSettle();
      expect(content.materials.single.unit, 'offcut bundle');
    },
  );

  testWidgets('edit, reorder and confirm removal on a narrow layout', (
    tester,
  ) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 700);

    var content = ProjectStructure(
      materials: [],
      tools: [],
      steps: const [
        ProjectStep(
          id: 'cut',
          title: 'Cut',
          instruction: 'Cut reclaimed cloth.',
          isRequired: true,
        ),
        ProjectStep(
          id: 'tie',
          title: 'Tie',
          instruction: 'Tie a knot.',
          isRequired: true,
          isChecked: true,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: ProjectStructureEditor(
                content: content,
                enabled: true,
                onChanged: (updated) => setState(() => content = updated),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Tutorial steps'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Move Tie up'));
    await tester.pumpAndSettle();
    expect(content.steps.map((step) => step.id), ['tie', 'cut']);
    expect(content.steps.first.isChecked, isTrue);

    await tester.tap(find.byTooltip('Edit Tie'));
    await tester.pumpAndSettle();
    final instructions = find.byType(TextFormField).at(1);
    await tester.enterText(instructions, '');
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expect(find.text('Enter instructions.'), findsOneWidget);
    await tester.enterText(instructions, 'Use a square knot.');
    await tester.tap(find.text('Required for completion'));
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expect(content.steps.first.isRequired, isFalse);
    expect(content.steps.first.isChecked, isFalse);

    await tester.tap(find.byTooltip('Remove Cut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(content.steps, hasLength(2));
    await tester.tap(find.byTooltip('Remove Cut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(content.steps.single.id, 'tie');
    expect(tester.takeException(), isNull);
  });
}
