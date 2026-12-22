import 'dart:async';

import 'package:dart_application/app/destinations.dart';
import 'package:dart_application/features/projects/application/project_providers.dart';
import 'package:dart_application/features/projects/data/prototype_project_store.dart';
import 'package:dart_application/layouts/page_gutter.dart';
import 'package:dart_application/models/project.dart';
import 'package:dart_application/screens/gallery/community_gallery_screen.dart';
import 'package:dart_application/screens/onboarding/onboarding_1.dart';
import 'package:dart_application/screens/onboarding/onboarding_2.dart';
import 'package:dart_application/screens/onboarding/onboarding_3.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:dart_application/widgets/async_content.dart';
import 'package:dart_application/widgets/floating_pill_navigation_bar.dart';
import 'package:dart_application/widgets/onboarding/onboarding_template.dart';
import 'package:dart_application/widgets/project_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_app.dart';

const _pages = [onboardingPage1, onboardingPage2, onboardingPage3];

const _viewports = [
  Size(320, 568),
  Size(390, 844),
  Size(768, 1024),
  Size(1280, 800),
  Size(568, 320),
];

Widget _app(Widget home, {double scale = 1, bool reduceMotion = false}) {
  return ProviderScope(
    overrides: [
      projectStoreProvider.overrideWith((ref) {
        final store = PrototypeProjectStore();
        ref.onDispose(store.dispose);
        return store;
      }),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: home,
      builder: _scaledMedia(scale, reduceMotion: reduceMotion),
    ),
  );
}

TransitionBuilder _scaledMedia(double scale, {bool reduceMotion = false}) =>
    (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: reduceMotion,
      ),
      child: child!,
    );

void _setViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  final (light, dark) = first > second ? (first, second) : (second, first);
  return (light + 0.05) / (dark + 0.05);
}

void main() {
  test('light Material 3 palette and typography use the approved roles', () {
    final theme = AppTheme.light;
    final colors = theme.colorScheme;

    expect(theme.useMaterial3, isTrue);
    expect(theme.brightness, Brightness.light);
    expect(colors.primary.toARGB32(), 0xFF245C43);
    expect(colors.secondary.toARGB32(), 0xFF6D9B75);
    expect(colors.primaryContainer.toARGB32(), 0xFFDDEBDD);
    expect(theme.scaffoldBackgroundColor.toARGB32(), 0xFFF7F7F0);
    expect(colors.tertiary.toARGB32(), 0xFFE8A95B);
    expect(colors.onSurface.toARGB32(), 0xFF202B25);
    expect(colors.onSurfaceVariant.toARGB32(), 0xFF53645A);
    expect(colors.error.toARGB32(), 0xFFB3261E);

    for (final (style, size, lineHeight) in [
      (theme.textTheme.displaySmall!, 32, 40),
      (theme.textTheme.headlineSmall!, 24, 32),
      (theme.textTheme.titleLarge!, 20, 28),
      (theme.textTheme.titleMedium!, 16, 24),
      (theme.textTheme.bodyLarge!, 16, 24),
      (theme.textTheme.bodyMedium!, 14, 20),
      (theme.textTheme.bodySmall!, 12, 18),
      (theme.textTheme.labelMedium!, 12, 18),
      (theme.textTheme.labelLarge!, 14, 20),
    ]) {
      expect(style.fontSize, size);
      expect(style.fontFamily, 'Plus Jakarta Sans');
      expect(style.height! * size, closeTo(lineHeight, 0.0001));
    }
  });

  test('semantic text, control boundaries and focus meet contrast targets', () {
    final theme = AppTheme.light;
    final colors = theme.colorScheme;

    for (final (label, foreground, background, minimum) in [
      ('text on card', colors.onSurface, colors.surface, 4.5),
      ('text on canvas', colors.onSurface, theme.scaffoldBackgroundColor, 4.5),
      (
        'supporting on canvas',
        colors.onSurfaceVariant,
        theme.scaffoldBackgroundColor,
        4.5,
      ),
      ('supporting on card', colors.onSurfaceVariant, colors.surface, 4.5),
      (
        'supporting on disabled fill',
        colors.onSurfaceVariant,
        AppColors.disabledSurface,
        4.5,
      ),
      ('selected pill label', colors.primary, colors.primaryContainer, 4.5),
      (
        'selected chip label',
        colors.onPrimaryContainer,
        colors.primaryContainer,
        4.5,
      ),
      ('sage accent text', colors.onSecondary, colors.secondary, 4.5),
      ('orange accent text', colors.onTertiary, colors.tertiary, 4.5),
      ('heading on canvas', colors.primary, theme.scaffoldBackgroundColor, 3.0),
      ('primary button text', colors.onPrimary, colors.primary, 4.5),
      ('outlined button text', colors.primary, colors.surface, 4.5),
      (
        'validation on canvas',
        colors.error,
        theme.scaffoldBackgroundColor,
        4.5,
      ),
      ('error message on surface', colors.error, colors.surface, 4.5),
      (
        'error icon on error container',
        colors.onErrorContainer,
        colors.errorContainer,
        3.0,
      ),
      ('snackbar text', colors.onInverseSurface, colors.inverseSurface, 4.5),
      (
        'banner text on gradient endpoint',
        colors.onPrimary,
        AppColors.forestHighlight,
        4.5,
      ),
      (
        'field border on canvas',
        colors.outline,
        theme.scaffoldBackgroundColor,
        3.0,
      ),
      ('field border on surface', colors.outline, colors.surface, 3.0),
      ('progress fill on track', colors.primary, colors.primaryContainer, 3.0),
    ]) {
      expect(
        _contrast(foreground, background),
        greaterThanOrEqualTo(minimum),
        reason: label,
      );
    }

    final primaryStyle = theme.filledButtonTheme.style!;
    const focused = {WidgetState.focused};
    final focusedBackground = Color.alphaBlend(
      primaryStyle.overlayColor!.resolve(focused)!,
      colors.primary,
    );
    expect(
      _contrast(colors.onPrimary, focusedBackground),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(primaryStyle.side!.resolve(focused)!.color, focusedBackground),
      greaterThanOrEqualTo(3),
    );
  });

  testWidgets('page gutters switch at 600 and 840 and cap wide content', (
    tester,
  ) async {
    _setViewport(tester, const Size(1024, 768));
    expect(AppBreakpoints.of(599), AppWidth.compact);
    expect(AppBreakpoints.of(600), AppWidth.medium);
    expect(AppBreakpoints.of(839), AppWidth.medium);
    expect(AppBreakpoints.of(840), AppWidth.expanded);
    const content = Key('content');

    for (final (width, left) in [
      (599.0, 16.0),
      (600.0, 24.0),
      (839.0, 24.0),
      (840.0, 24.0),
    ]) {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: const PageGutter(
                  child: SizedBox(key: content, height: 48),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(content)).width, width - 2 * left);
    }

    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: PageGutter(
            maxWidth: 480,
            child: SizedBox(key: content, width: double.infinity, height: 48),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(content)).width, 480);
  });

  for (final size in _viewports) {
    testWidgets(
      'all onboarding pages remain usable at ${size.width}×${size.height} and 200% text',
      (tester) async {
        _setViewport(tester, size);
        await tester.pumpWidget(
          testApp(
            initialLocation: AppRoute.onboarding.path,
            builder: _scaledMedia(2, reduceMotion: true),
          ),
        );
        await tester.pumpAndSettle();

        for (final page in _pages) {
          final view = tester.getRect(find.byType(PageView));
          final title = find.text(page.title);
          final description = find.text(page.description);
          final frame = find.ancestor(
            of: find.byWidgetPredicate(
              (widget) =>
                  widget is Image &&
                  widget.image is AssetImage &&
                  (widget.image as AssetImage).assetName == page.imageAsset,
            ),
            matching: find.byType(OnboardingIllustrationFrame),
          );
          final next = find.widgetWithText(
            FilledButton,
            page.pageIndex == 2 ? 'Get started' : 'Next',
          );

          expect(
            find.bySemanticsLabel('Page ${page.pageIndex + 1} of 3'),
            findsOneWidget,
          );
          expect(tester.getSize(frame).width, view.width);
          final image = tester.widget<Image>(
            find.descendant(of: frame, matching: find.byType(Image)),
          );
          expect(image.fit, BoxFit.contain);
          expect(image.excludeFromSemantics, isTrue);
          expect(tester.getTopLeft(title).dx, greaterThanOrEqualTo(view.left));
          expect(
            tester.getBottomRight(title).dx,
            lessThanOrEqualTo(view.right),
          );
          expect(tester.getSize(next).height, greaterThanOrEqualTo(48));
          expect(
            tester.getBottomRight(next).dy,
            lessThanOrEqualTo(size.height),
          );

          await Scrollable.ensureVisible(tester.element(description));
          await tester.pumpAndSettle();
          expect(
            tester.getTopLeft(description).dy,
            inInclusiveRange(view.top - 1, view.bottom),
          );
          await Scrollable.ensureVisible(
            tester.element(description),
            alignment: 1,
          );
          await tester.pumpAndSettle();
          expect(
            tester.getBottomRight(description).dy,
            inInclusiveRange(view.top, view.bottom + 1),
          );
          expect(tester.takeException(), isNull);
          await tester.tap(next);
          if (page.pageIndex < 2) {
            await tester.pump();
            expect(
              find.bySemanticsLabel('Page ${page.pageIndex + 2} of 3'),
              findsOneWidget,
            );
          }
          await tester.pumpAndSettle();
        }
        expect(find.text('Welcome back'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Skip opens login and onboarding respects safe insets', (
    tester,
  ) async {
    _setViewport(tester, const Size(320, 568));
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
    addTearDown(tester.view.resetPadding);
    await tester.pumpWidget(testApp(initialLocation: AppRoute.onboarding.path));
    await tester.pumpAndSettle();

    final skip = find.widgetWithText(TextButton, 'Skip');
    expect(tester.getTopLeft(skip).dy, greaterThanOrEqualTo(24));
    expect(tester.getSize(skip).height, greaterThanOrEqualTo(48));
    expect(
      tester.getBottomRight(find.widgetWithText(FilledButton, 'Next')).dy,
      lessThanOrEqualTo(548),
    );
    await tester.tap(skip);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('local font and license ship with the app', (tester) async {
    final font = await rootBundle.load('assets/fonts/PlusJakartaSans.ttf');
    expect(font.getUint32(0), 0x00010000);
    expect(
      await rootBundle.loadString('assets/fonts/OFL.txt'),
      contains('SIL OPEN FONT LICENSE Version 1.1'),
    );
  });

  testWidgets(
    'expanded navigation is compact, labelled and keyboard reachable',
    (tester) async {
      _setViewport(tester, const Size(1280, 800));
      var index = 0;
      await tester.pumpWidget(
        _app(
          Scaffold(
            bottomNavigationBar: FloatingPillNavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => index = i,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.widgetWithText(TextButton, 'My Projects');
      expect(tester.getSize(button).height, inInclusiveRange(48, 52));
      expect(
        tester.getCenter(find.byIcon(Icons.folder_open_outlined)).dx,
        lessThan(tester.getTopLeft(find.text('My Projects')).dx),
      );
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(index, 2);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    },
  );

  testWidgets('floating navigation exposes selection and keyboard controls', (
    tester,
  ) async {
    _setViewport(tester, const Size(320, 568));
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.resetPadding);

    var selected = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: const SizedBox.expand(),
            bottomNavigationBar: FloatingPillNavigationBar(
              selectedIndex: selected,
              onDestinationSelected: (index) =>
                  setState(() => selected = index),
            ),
          ),
        ),
        scale: 2,
      ),
    );

    for (final label in ['Home', 'Explore', 'My Projects', 'Profile']) {
      final target = find.widgetWithText(TextButton, label);
      expect(target.hitTestable(), findsOneWidget);
      expect(tester.getSize(target).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(target).height, greaterThanOrEqualTo(48));
      expect(tester.getBottomRight(target).dy, lessThanOrEqualTo(544));
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context?.widget, isA<Focus>());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final exploreButton = find.widgetWithText(TextButton, 'Explore');
    final shape =
        tester
                .widgetList<Material>(
                  find.descendant(
                    of: exploreButton,
                    matching: find.byType(Material),
                  ),
                )
                .first
                .shape!
            as OutlinedBorder;
    expect(shape.side.width, AppInteraction.focusWidth);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Explore'))
          .flagsCollection
          .isSelected
          .toBoolOrNull(),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('gallery search, chips and empty state fit with the keyboard', (
    tester,
  ) async {
    _setViewport(tester, const Size(568, 320));
    await tester.pumpWidget(_app(const CommunityGalleryScreen(), scale: 2));

    expect(
      tester.getSize(find.byType(ChoiceChip).first).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      find.bySemanticsLabel('Search projects or materials'),
      findsOneWidget,
    );
    final search = find.byType(TextField);
    await tester.enterText(search, 'P2-01 no matching project');
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byTooltip('Clear search')).height,
      greaterThanOrEqualTo(48),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 138);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final empty = find.text('No projects found');
    await tester.scrollUntilVisible(
      empty,
      48,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(empty.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cards preserve long titles and expose the private status menu', (
    tester,
  ) async {
    _setViewport(tester, const Size(320, 568));
    const title = 'A long title for a reusable weekend project';
    const fixture = Project(
      id: 'design-test-project',
      title: title,
      description: 'Keep the description readable when project names wrap.',
      category: 'Garden',
      materials: ['Tin can'],
      tools: [],
      steps: [],
      difficulty: 'Easy',
      estimatedTime: '20 min',
      icon: Icons.yard_outlined,
      iconBackground: AppColors.mint,
    );

    String? selectedStatus;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: SafeArea(
            child: PageGutter(
              child: ListView(
                children: [
                  ProjectCard(
                    project: fixture,
                    showStatus: true,
                    onStatusChanged: (status) => selectedStatus = status,
                  ),
                ],
              ),
            ),
          ),
        ),
        scale: 2,
      ),
    );
    expect(find.text(title), findsOneWidget);
    expect(tester.widget<Text>(find.text(title)).maxLines, isNull);
    expect(find.text('Garden · Easy'), findsOneWidget);
    expect(find.text(ProjectStatus.notStarted), findsOneWidget);
    final statusMenu = find.byTooltip('Update project status');
    expect(tester.getSize(statusMenu).width, greaterThanOrEqualTo(48));
    await tester.tap(statusMenu);
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(PopupMenuItem<String>, ProjectStatus.completed),
      findsNothing,
    );
    await tester.tap(
      find.widgetWithText(PopupMenuItem<String>, ProjectStatus.inProgress),
    );
    expect(selectedStatus, ProjectStatus.inProgress);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'home scrolls past featured cards at 200% text without hiding tabs',
    (tester) async {
      _setViewport(tester, const Size(320, 568));
      await tester.pumpWidget(
        testApp(
          initialLocation: AppRoute.home.path,
          signedIn: true,
          builder: _scaledMedia(2),
        ),
      );
      await tester.pumpAndSettle();
      final note = find.text(
        'Small acts of reuse support responsible consumption.',
      );
      await tester.ensureVisible(note);
      await tester.pumpAndSettle();
      expect(note.hitTestable(), findsOneWidget);
      expect(
        find.widgetWithText(TextButton, 'My Projects').hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FutureBuilder presents loading, retry, empty action and populated content',
    (tester) async {
      final first = Completer<List<String>>();
      final retry = Completer<List<String>>();
      final refreshed = Completer<List<String>>();
      Future<List<String>> result = first.future;

      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => FutureBuilder<List<String>>(
                  future: result,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return AsyncContent.loading(message: 'Loading projects');
                    }
                    if (snapshot.hasError) {
                      return AsyncContent.error(
                        message: 'Check the connection and try again.',
                        onRetry: () => setState(() {
                          result = retry.future;
                        }),
                      );
                    }
                    final items = snapshot.requireData;
                    if (items.isEmpty) {
                      return AsyncContent.empty(
                        title: 'No saved projects',
                        message: 'Saved projects appear here.',
                        action: (
                          label: 'Refresh projects',
                          onPressed: () => setState(() {
                            result = refreshed.future;
                          }),
                        ),
                      );
                    }
                    return AsyncContent.data(Text(items.single));
                  },
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel('Loading projects'), findsOneWidget);
      first.completeError(StateError('Test fixture failure'));
      await tester.pumpAndSettle();
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(find.textContaining('Test fixture failure'), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Retry'));
      await tester.pump();
      expect(find.bySemanticsLabel('Loading projects'), findsOneWidget);
      retry.complete([]);
      await tester.pumpAndSettle();
      expect(find.text('No saved projects'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Refresh projects'));
      await tester.pump();
      refreshed.complete(['Paper planter']);
      await tester.pumpAndSettle();
      expect(find.text('Paper planter'), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
    },
  );

  testWidgets(
    'reduced motion leaves loading status visible without a spinner',
    (tester) async {
      await tester.pumpWidget(
        _app(Scaffold(body: AsyncContent.loading()), reduceMotion: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Loading'), findsOneWidget);
      expect(find.byIcon(Icons.hourglass_empty_rounded), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );
}
