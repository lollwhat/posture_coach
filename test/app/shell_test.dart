/// The app shell (D51, U2): the tab bar, the Exercises tab with its filter
/// chips and pick mode, and Start at the dose set on the exercise screen
/// (RO-1, D52).
library;

import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/widgets/floating_tab_bar.dart';
import 'package:posture_coach/features/about/about_screen.dart';
import 'package:posture_coach/features/routines/run_screen.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/exercise/exercise_screen.dart';
import 'package:posture_coach/features/exercises/exercises_screen.dart';
import 'package:posture_coach/features/history/history_screen.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/home/home_screen.dart';

import '../support/accessibility.dart';
import '../support/coaching_run_driver.dart';
import '../support/test_content.dart';

Finder _tab(String label) => find.byKey(ValueKey('tab-$label'));
final _tabBar = find.byType(FloatingTabBar);

/// The names of the exercise rows on screen, top to bottom.
List<String> _rows(WidgetTester tester) => [
  for (final id in ['wall_slide', 'split_squat'])
    if (find.byKey(ValueKey('exercise_$id')).evaluate().isNotEmpty) id,
];

void main() {
  group('tab bar (D51)', () {
    testWidgets('Home, Exercises and History; each opens its tab', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      expect(_tabBar, findsOneWidget);
      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.tap(_tab('Exercises'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.exercises);
      expect(find.byType(ExercisesScreen), findsOneWidget);

      await tester.tap(_tab('History'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.history);
      expect(find.byType(HistoryScreen), findsOneWidget);

      await tester.tap(_tab('Home'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.home);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('each tab keeps its own stack', (tester) async {
      final container = await pumpApp(tester);
      // Home's stack: Home, then About on top.
      await tester.tap(find.byTooltip('About'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(_tabBar, findsOneWidget);

      // The Exercises tab, filtered, then back to Home: About is still open.
      await tester.tap(_tab('Exercises'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filter_hips_legs')));
      await tester.pumpAndSettle();
      await tester.tap(_tab('Home'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.about);
      expect(find.byType(AboutScreen), findsOneWidget);

      // And the Exercises tab kept its filter.
      await tester.tap(_tab('Exercises'));
      await tester.pumpAndSettle();
      expect(_rows(tester), ['split_squat']);

      // Tapping the current tab again goes to the start of its stack.
      await tester.tap(_tab('Home'));
      await tester.pumpAndSettle();
      await tester.tap(_tab('Home'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.home);
      expect(find.byType(AboutScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('the About pages open in the Home tab: the tab bar stays, Back '
        'returns to About, and Home again clears them (polish)', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      await tester.tap(find.byTooltip('About'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('about_safety')));
      await tester.pumpAndSettle();
      expect(find.byType(AboutSafetyScreen), findsOneWidget);
      expect(_tabBar, findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(AboutSafetyScreen), findsNothing);
      expect(find.byType(AboutScreen), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('about_privacy')));
      await tester.pumpAndSettle();
      expect(find.byType(AboutPrivacyScreen), findsOneWidget);
      await tester.tap(_tab('Home'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.home);
      expect(find.byType(AboutPrivacyScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('the selected tab is announced as selected, and shown by '
        'weight as well as colour (D55)', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      final home = tester.getSemantics(_tab('Home'));
      final exercises = tester.getSemantics(_tab('Exercises'));
      expect(home.flagsCollection.isSelected, Tristate.isTrue);
      expect(exercises.flagsCollection.isSelected, Tristate.isFalse);
      FontWeight? weight(String label) => tester
          .widget<Text>(
            find.descendant(of: _tab(label), matching: find.text(label)),
          )
          .style
          ?.fontWeight;
      expect(weight('Home'), FontWeight.w600);
      expect(weight('Exercises'), FontWeight.w400);
      handle.dispose();
    });

    testWidgets('the exercise screen and coaching open above the shell, with '
        'no tab bar', (tester) async {
      // Coaching loads through the bundle, whose cache holds futures from
      // an earlier test's clock (as in app_flow_test).
      rootBundle.clear();
      final container = await pumpApp(tester);
      routerOf(container).go(Routes.exercises);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exercise_wall_slide')));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseScreen), findsOneWidget);
      expect(_tabBar.hitTestable(), findsNothing);

      routerOf(container).go(Routes.coach('wall_slide'));
      await tester.pumpAndSettle();
      expect(find.byType(CoachingScreen), findsOneWidget);
      expect(_tabBar.hitTestable(), findsNothing);
    });

    testWidgets('no tab bar on a content stop screen (D19)', (tester) async {
      await pumpApp(tester, assets: placeholderHomeContent());
      expect(find.text('Content not ready'), findsOneWidget);
      expect(_tabBar, findsNothing);
    });
  });

  group('Exercises tab (HO-1)', () {
    testWidgets('title, subtitle, and every library exercise with its dose, '
        'view and Last time line', (tester) async {
      useScreen(tester, tallScreen);
      final store = InMemoryUserDataStore();
      await storeRun(store, 'wall_slide', at: DateTime(2026, 12, 6, 9));
      final container = await pumpApp(tester, store: store);
      routerOf(container).go(Routes.exercises);
      await tester.pumpAndSettle();

      expect(find.text('Exercises').first, findsOneWidget);
      expect(find.text("Coached with your phone's camera"), findsOneWidget);
      expect(_rows(tester), ['wall_slide', 'split_squat']);
      expect(find.text('1 × 10 · Front view'), findsOneWidget);
      expect(find.text('1 × 10 each side · Side view'), findsOneWidget);
      expect(find.textContaining('Last time: 6 Dec'), findsOneWidget);
      expect(find.text('Not done yet'), findsOneWidget);
    });

    testWidgets('filter chips: All, then each body part; the selected one '
        'is announced and ticked', (tester) async {
      final handle = tester.ensureSemantics();
      final container = await pumpApp(tester);
      routerOf(container).go(Routes.exercises);
      await tester.pumpAndSettle();

      bool selected(String key) =>
          tester
              .getSemantics(find.byKey(ValueKey(key)))
              .flagsCollection
              .isSelected ==
          Tristate.isTrue;
      Finder tick(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byIcon(Icons.check),
      );

      expect(selected('filter_all'), isTrue);
      expect(tick('filter_all'), findsOneWidget);
      expect(_rows(tester), ['wall_slide', 'split_squat']);

      await tester.tap(
        find.byKey(const ValueKey('filter_shoulders_upper_back')),
      );
      await tester.pumpAndSettle();
      expect(selected('filter_shoulders_upper_back'), isTrue);
      expect(selected('filter_all'), isFalse);
      expect(tick('filter_all'), findsNothing);
      expect(tick('filter_shoulders_upper_back'), findsOneWidget);
      expect(_rows(tester), ['wall_slide']);

      await tester.tap(find.byKey(const ValueKey('filter_hips_legs')));
      await tester.pumpAndSettle();
      expect(_rows(tester), ['split_squat']);

      await tester.tap(find.byKey(const ValueKey('filter_all')));
      await tester.pumpAndSettle();
      expect(_rows(tester), ['wall_slide', 'split_squat']);
      handle.dispose();
    });

    testWidgets('a row opens its exercise screen', (tester) async {
      final container = await pumpApp(tester);
      routerOf(container).go(Routes.exercises);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exercise_split_squat')));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.exercise('split_squat'));
      expect(find.byType(ExerciseScreen), findsOneWidget);
      // Back returns to the tab.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.exercises);
    });

    testWidgets('pick mode gives back the chosen id and opens nothing (R4)', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      final picked = routerOf(container).push<String>(Routes.pickExercise);
      await tester.pumpAndSettle();
      expect(find.text('Add an exercise'), findsOneWidget);
      expect(_tabBar.hitTestable(), findsNothing);
      await tester.tap(find.byKey(const ValueKey('filter_hips_legs')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exercise_split_squat')));
      await tester.pumpAndSettle();
      expect(await picked, 'split_squat');
      expect(find.byType(ExerciseScreen), findsNothing);
      expect(locationOf(container), Routes.home);
    });

    testWidgets('pick mode closed with Close gives nothing', (tester) async {
      final container = await pumpApp(tester);
      final picked = routerOf(container).push<String>(Routes.pickExercise);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(await picked, isNull);
    });
  });

  group('exercise screen dose (RO-1, D52)', () {
    testWidgets('the dose line starts at the catalogue default; Change '
        'opens the sheet; Done shows the new dose', (tester) async {
      final run = CoachingRunDriver(tester);
      await run.openExercise();
      String line() =>
          tester.widget<Text>(find.byKey(const ValueKey('dose_line'))).data!;
      expect(line(), '1 × 10 · 30 s rest');
      await setSets(tester, 3);
      expect(line(), '3 × 10 · 30 s rest');
    });

    testWidgets('Start with a changed dose coaches at that dose', (
      tester,
    ) async {
      final run = CoachingRunDriver(tester);
      final container = await run.openExercise();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('dose_change')),
        100,
        scrollable: find
            .descendant(
              of: find.byType(ExerciseScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tapKey(tester, 'dose_change');
      Finder button(String row, String which) => find.descendant(
        of: find.byKey(ValueKey(row)),
        matching: find.byKey(ValueKey('stepper-$which')),
      );
      for (final (row, which, times) in [
        ('dose_sets', 'increase', 2),
        ('dose_reps', 'increase', 2),
        ('dose_rest', 'increase', 2),
      ]) {
        for (var i = 0; i < times; i++) {
          await tester.tap(button(row, which));
          await tester.pump();
        }
      }
      await tapText(tester, 'Done');
      await run.start();

      expect(locationOf(container), Routes.coach('wall_slide'));
      final dose = tester
          .widget<RoutineRunScreen>(find.byType(RoutineRunScreen))
          .request
          .routine
          .steps
          .single
          .dose;
      expect(
        (dose.sets, dose.reps, dose.holdSeconds, dose.restSeconds),
        (3, 12, null, 60),
      );
      final screen = tester.widget<CoachingScreen>(find.byType(CoachingScreen));
      expect(screen.totalSets, 3);
      expect(screen.targetReps, 12);
    });

    testWidgets('the dose is for this run only: a fresh exercise screen '
        'starts at the default again', (tester) async {
      final run = CoachingRunDriver(tester);
      final container = await run.openExercise();
      await setSets(tester, 2);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      unawaited(routerOf(container).push<void>(Routes.exercise('wall_slide')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('dose_line'))).data,
        '1 × 10 · 30 s rest',
      );
    });

    testWidgets('a coaching route opened without a dose runs the default', (
      tester,
    ) async {
      rootBundle.clear();
      final container = await pumpApp(tester);
      routerOf(container).go(Routes.coach('split_squat'));
      await tester.pumpAndSettle();
      final dose = tester
          .widget<RoutineRunScreen>(find.byType(RoutineRunScreen))
          .request
          .routine
          .steps
          .single
          .dose;
      expect(dose.toJson(), Dose(sets: 1, reps: 10, restSeconds: 30).toJson());
    });

    testWidgets('a dose of the wrong kind falls back to the default', (
      tester,
    ) async {
      rootBundle.clear();
      final container = await pumpApp(tester);
      unawaited(
        routerOf(container).push<void>(
          Routes.coach('split_squat'),
          extra: Dose(sets: 3, holdSeconds: 20, restSeconds: 60),
        ),
      );
      await tester.pumpAndSettle();
      final dose = tester
          .widget<RoutineRunScreen>(find.byType(RoutineRunScreen))
          .request
          .routine
          .steps
          .single
          .dose;
      expect(dose.toJson(), Dose(sets: 1, reps: 10, restSeconds: 30).toJson());
    });
  });

  group('layout at 390 × 844 (D54)', () {
    testWidgets('the exercise screen has no overflow, with the stop note '
        'and Start on screen without scrolling', (tester) async {
      useScreen(tester, const Size(390, 844));
      await pumpApp(tester);
      await tester.tap(_tab('Exercises'));
      await tester.pumpAndSettle();
      await scrollAndTap(
        tester,
        find.byKey(const ValueKey('exercise_wall_slide')),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('stop_note')).hitTestable(), findsOne);
      expect(
        find.byKey(const ValueKey('start_exercise')).hitTestable(),
        findsOne,
      );
      expectNoClippedText(tester);
    });

    testWidgets('the Exercises tab has no overflow; its list scrolls under '
        'the tab bar and its last row can scroll clear of it', (tester) async {
      useScreen(tester, const Size(390, 844));
      final container = await pumpApp(tester);
      routerOf(container).go(Routes.exercises);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectNoClippedText(tester);
      final list = find.byKey(const ValueKey('exercises_list'));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('exercise_split_squat')),
        100,
        scrollable: find
            .descendant(of: list, matching: find.byType(Scrollable))
            .first,
      );
      tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          )
          .position
          .jumpTo(
            tester
                .state<ScrollableState>(
                  find
                      .descendant(of: list, matching: find.byType(Scrollable))
                      .first,
                )
                .position
                .maxScrollExtent,
          );
      await tester.pumpAndSettle();
      final row = tester.getRect(
        find.byKey(const ValueKey('exercise_split_squat')),
      );
      final bar = tester.getRect(_tabBar);
      expect(row.bottom, lessThanOrEqualTo(bar.top));
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('the Exercises tab never clips at text scale $scale', (
        tester,
      ) async {
        useScreen(tester, smallPhone, textScale: scale);
        final container = await pumpApp(tester);
        routerOf(container).go(Routes.exercises);
        await tester.pumpAndSettle();
        await expectPageReadable(tester);
        for (final key in [
          'filter_all',
          'filter_hips_legs',
          'exercise_wall_slide',
          'exercise_split_squat',
        ]) {
          await expectReachable(tester, find.byKey(ValueKey(key)));
        }
      });
    }
  });
}
