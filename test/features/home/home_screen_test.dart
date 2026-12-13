import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/theme/tokens.dart';
import 'package:posture_coach/app/widgets/list_row.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/routines/builder_screen.dart';
import 'package:posture_coach/features/routines/run_change_over.dart';
import 'package:posture_coach/features/routines/ready_screen.dart';
import 'package:posture_coach/features/routines/run_screen.dart';

import '../../support/accessibility.dart';
import '../../support/routine_data.dart';
import '../../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

/// Thursday 10 Dec 2026, 9:00, as in the Home mockup.
final _thursday = DateTime(2026, 12, 10, 9);

String _dayLabel(WidgetTester tester, int i) =>
    tester.getSemantics(_key('week_day_$i')).label;

String _textOf(WidgetTester tester, Finder f) => tester.widget<Text>(f).data!;

/// Home (R4, `Main.html`).
void main() {
  late InMemoryUserDataStore store;
  setUp(() => store = InMemoryUserDataStore());

  Future<ProviderContainer> pumpHome(WidgetTester tester, {DateTime? now}) =>
      pumpApp(
        tester,
        store: store,
        overrides: [clockProvider.overrideWithValue(() => now ?? _thursday)],
      );

  group('with no runs', () {
    testWidgets('the day and date, 0 sessions, an empty week with today '
        'ringed, the first preset on the card, the presets and no routines', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await pumpHome(tester);
      expect(find.text('Thursday'), findsOneWidget);
      expect(
        _textOf(tester, _key('home_date_line')),
        '10 December · No sessions yet this week',
      );
      expect(_dayLabel(tester, 0), 'Monday');
      expect(_dayLabel(tester, 3), 'Thursday, today');
      expect(_dayLabel(tester, 6), 'Sunday');

      final card = _key('routine_card');
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      expect(inCard(find.text('Preset')), findsOneWidget);
      expect(inCard(find.text('Upper body')), findsOneWidget);
      expect(inCard(find.text('1 exercise · 2 sets')), findsOneWidget);
      expect(inCard(find.textContaining('Last done')), findsNothing);

      for (final id in ['upper_body', 'lower_body', 'full_routine']) {
        expect(_key('preset_$id'), findsOneWidget, reason: id);
      }
      expect(
        find.descendant(
          of: _key('preset_full_routine'),
          matching: find.text('2 exercises · 2 sets'),
        ),
        findsOneWidget,
      );
      expect(_key('no_routines'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('Start on the card runs the first preset as a preset, from '
        'its first change-over (R3)', (tester) async {
      useScreen(tester, tallScreen);
      final container = await pumpHome(tester);
      await tapKey(tester, 'routine_card_start');
      expect(locationOf(container), Routes.run);
      expect(find.byType(RoutineRunScreen), findsOneWidget);
      expect(find.text('Exercise 1 of 1'), findsOneWidget);
      final request = tester
          .widget<RoutineRunScreen>(find.byType(RoutineRunScreen))
          .request;
      expect(request.presetId, 'upper_body');
      expect(request.single, isFalse);
      expect(request.routine.name, 'Upper body');
    });
  });

  group('with one run', () {
    testWidgets('a finished run of a saved routine: 1 session, its day '
        'filled, the routine on the card with Last done', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      final routine = await storeRoutine(
        store,
        'Physio plan, morning',
        ['wall_slide', 'split_squat'],
        sets: 2,
        at: DateTime(2026, 12, 1),
      );
      await storeRoutineRun(store, routine, at: DateTime(2026, 12, 8, 7));
      await pumpHome(tester);

      expect(
        _textOf(tester, _key('home_date_line')),
        '10 December · 1 session this week',
      );
      expect(_dayLabel(tester, 1), 'Tuesday, session done');
      expect(_dayLabel(tester, 3), 'Thursday, today');
      final card = _key('routine_card');
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      expect(inCard(find.text('Last done Tue 8 Dec')), findsOneWidget);
      expect(inCard(find.text('Physio plan, morning')), findsOneWidget);
      expect(inCard(find.text('2 exercises · 4 sets')), findsOneWidget);

      // Two steps: Ready first, to reorder (R7).
      await tapKey(tester, 'routine_card_start');
      expect(find.byType(RoutineReadyScreen), findsOneWidget);
      await tapKey(tester, 'ready_start');
      final request = tester
          .widget<RoutineRunScreen>(find.byType(RoutineRunScreen))
          .request;
      expect(request.routine.id, routine.id);
      expect(request.presetId, isNull);
      expect(find.text('Exercise 1 of 2'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a run of a preset puts that preset on the card', (
      tester,
    ) async {
      useScreen(tester, tallScreen);
      final full = Routine(
        name: 'Full routine',
        isPreset: true,
        steps: [testStep('wall_slide'), testStep('split_squat')],
      );
      await storeRoutineRun(
        store,
        full,
        at: DateTime(2026, 12, 9, 7),
        presetId: 'full_routine',
      );
      await pumpHome(tester);
      expect(_textOf(tester, _key('routine_card_name')), 'Full routine');
      expect(find.text('Last done Wed 9 Dec'), findsOneWidget);
    });

    testWidgets('a finished standalone exercise counts on Home and appears '
        'in Exercises history (D57, D59)', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      final at = DateTime(2026, 12, 9, 7);
      final runId = await storeRunWithSteps(
        store,
        Routine(name: 'Wall slide', steps: [testStep('wall_slide')]),
        at: at,
        steps: [
          (
            StepResult.done,
            [testSet('wall_slide', name: 'Wall slide', at: at)],
          ),
        ],
        single: true,
      );
      final entryId = (await store.exerciseHistory.entries()).single.id;
      await pumpHome(tester);

      expect(
        _textOf(tester, _key('home_date_line')),
        '10 December · 1 session this week',
      );
      expect(_dayLabel(tester, 2), 'Wednesday, session done');
      expect(_textOf(tester, _key('routine_card_name')), 'Upper body');
      expect(find.textContaining('Last done'), findsNothing);

      await tapKey(tester, 'tab-History');
      expect(_key('runs_empty'), findsOneWidget);
      expect(_key('run_line_$runId'), findsNothing);
      await tapKey(tester, 'segment-Exercises');
      expect(
        find.descendant(
          of: _key('entry_$entryId'),
          matching: find.text('2 reps'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('an ended-early run puts its routine on the card but does '
        'not count for the week', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      final routine = await storeRoutine(store, 'Evening legs', [
        'split_squat',
      ], at: DateTime(2026, 12, 1));
      await storeRoutineRun(
        store,
        routine,
        at: DateTime(2026, 12, 8, 7),
        finished: false,
      );
      await pumpHome(tester);
      expect(
        _textOf(tester, _key('home_date_line')),
        '10 December · No sessions yet this week',
      );
      expect(_dayLabel(tester, 1), 'Tuesday');
      expect(_textOf(tester, _key('routine_card_name')), 'Evening legs');
      expect(find.text('Last done Tue 8 Dec'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('unfinished and in-progress runs with saved sets do not '
        'count for the week', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      final routine = await storeRoutine(store, 'Morning stretches', [
        'wall_slide',
        'split_squat',
      ], at: DateTime(2026, 12, 1));
      final tuesday = DateTime(2026, 12, 8, 7);
      final wednesday = DateTime(2026, 12, 9, 7);
      // Closing an unfinished run closes all open runs, so seed it first.
      await storeRunWithSteps(
        store,
        routine,
        at: tuesday,
        steps: [
          (StepResult.done, [testSet('wall_slide', at: tuesday)]),
        ],
        end: TestRunEnd.unfinished,
      );
      await storeRunWithSteps(
        store,
        routine,
        at: wednesday,
        steps: [
          (StepResult.done, [testSet('wall_slide', at: wednesday)]),
        ],
        end: TestRunEnd.inProgress,
      );
      await pumpHome(tester);

      expect(
        _textOf(tester, _key('home_date_line')),
        '10 December · No sessions yet this week',
      );
      expect(_dayLabel(tester, 1), 'Tuesday');
      expect(_dayLabel(tester, 2), 'Wednesday');
      expect(_textOf(tester, _key('routine_card_name')), 'Morning stretches');
      expect(find.text('Last done Tue 8 Dec'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a deleted routine\'s run leaves the card to the first '
        'preset', (tester) async {
      useScreen(tester, tallScreen);
      final routine = await storeRoutine(store, 'Gone', [
        'wall_slide',
      ], at: DateTime(2026, 12, 1));
      await storeRoutineRun(store, routine, at: DateTime(2026, 12, 8, 7));
      await store.routines.delete(routine.id);
      await pumpHome(tester);
      expect(_textOf(tester, _key('routine_card_name')), 'Upper body');
      // Still a session this week: the run happened.
      expect(
        _textOf(tester, _key('home_date_line')),
        '10 December · 1 session this week',
      );
    });

    testWidgets('a run finished in the app updates Home: count, day and '
        'card', (tester) async {
      useScreen(tester, tallScreen);
      final container = await pumpHome(tester);
      expect(
        _textOf(tester, _key('home_date_line')),
        '10 December · No sessions yet this week',
      );
      // What the runner stores when a preset run ends, then its refresh.
      final runs = container.read(routineRunRepositoryProvider);
      final lower = Routine(
        name: 'Lower body',
        isPreset: true,
        steps: [testStep('split_squat')],
      );
      final id = await runs.startRun(lower, _thursday, presetId: 'lower_body');
      // A run counts once it has a saved set (developer's decision, 10 Dec).
      final history = container.read(exerciseHistoryRepositoryProvider);
      final set = testSet('split_squat', at: _thursday);
      final entryId = await history.startEntry(set);
      await runs.recordStep(
        id,
        0,
        StepOutcome(StepResult.done, entryId: entryId),
      );
      await runs.finishRun(id, _thursday.add(const Duration(minutes: 5)));
      container.invalidate(storedRunsProvider);
      await tester.pumpAndSettle();
      expect(
        _textOf(tester, _key('home_date_line')),
        '10 December · 1 session this week',
      );
      expect(_textOf(tester, _key('routine_card_name')), 'Lower body');
    });
  });

  testWidgets('a run finished without a saved set leaves the week empty '
      'and the default preset on the card (D59)', (tester) async {
    final handle = tester.ensureSemantics();
    useScreen(tester, tallScreen);
    final container = await pumpHome(tester);
    expect(_textOf(tester, _key('routine_card_name')), 'Upper body');
    expect(find.text('Preset'), findsOneWidget);
    await tapKey(tester, 'routine_card_start');
    await tester.pump(ChangeOverView.tapGuard);
    // Skipping the only step finishes the run without saving a set.
    await tapKey(tester, 'change-over-skip');
    await tapKey(tester, 'routine-summary-done');
    expect(locationOf(container), Routes.home);
    expect(
      _textOf(tester, _key('home_date_line')),
      '10 December · No sessions yet this week',
    );
    expect(_dayLabel(tester, 3), 'Thursday, today');
    expect(find.text('Preset'), findsOneWidget);
    expect(_textOf(tester, _key('routine_card_name')), 'Upper body');
    expect(find.textContaining('Last done'), findsNothing);
    handle.dispose();
  });

  group('week strip across a week boundary', () {
    final runs = [
      DateTime(2026, 12, 6, 20), // Sunday of last week
      DateTime(2026, 12, 6, 23, 45), // Starts last week, finishes this Monday
      DateTime(2026, 12, 13, 20), // Sunday of this week
    ];

    Future<void> seed() async {
      final routine = await storeRoutine(store, 'R', [
        'wall_slide',
      ], at: DateTime(2026, 12, 1));
      for (final at in runs) {
        await storeRunWithSteps(
          store,
          routine,
          at: at,
          steps: [
            (StepResult.done, [testSet('wall_slide', at: at)]),
          ],
        );
      }
    }

    testWidgets('on Sunday: this week\'s Monday and Sunday, not last '
        'Sunday', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await seed();
      await pumpHome(tester, now: DateTime(2026, 12, 13, 21));
      expect(find.text('Sunday'), findsOneWidget);
      expect(
        _textOf(tester, _key('home_date_line')),
        '13 December · 2 sessions this week',
      );
      expect(_dayLabel(tester, 0), 'Monday, session done');
      expect(_dayLabel(tester, 6), 'Sunday, today, session done');
      handle.dispose();
    });

    testWidgets('left open past midnight, Home rolls over to the new day '
        'and week (D62)', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await seed();
      var now = DateTime(2026, 12, 13, 23, 59, 30);
      await pumpApp(
        tester,
        store: store,
        overrides: [clockProvider.overrideWithValue(() => now)],
      );
      expect(find.text('Sunday'), findsOneWidget);
      expect(_dayLabel(tester, 6), 'Sunday, today, session done');
      // The clock moves on with nothing else happening on Home.
      now = DateTime(2026, 12, 14, 0, 0, 5);
      await tester.pump(const Duration(seconds: 35));
      expect(find.text('Monday'), findsOneWidget);
      expect(
        _textOf(tester, _key('home_date_line')),
        '14 December · No sessions yet this week',
      );
      expect(_dayLabel(tester, 0), 'Monday, today');
      expect(_dayLabel(tester, 6), 'Sunday');
      handle.dispose();
    });

    testWidgets('coming back to the app on a new day shows that day (D62)', (
      tester,
    ) async {
      useScreen(tester, tallScreen);
      var now = DateTime(2026, 12, 10, 22);
      await pumpApp(
        tester,
        store: store,
        overrides: [clockProvider.overrideWithValue(() => now)],
      );
      expect(find.text('Thursday'), findsOneWidget);
      now = DateTime(2026, 12, 11, 8);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Friday'), findsOneWidget);
      expect(
        _textOf(tester, _key('home_date_line')),
        '11 December · No sessions yet this week',
      );
    });

    testWidgets('the next Monday starts an empty week: nothing carries '
        'over', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await seed();
      await pumpHome(tester, now: DateTime(2026, 12, 14, 7));
      expect(
        _textOf(tester, _key('home_date_line')),
        '14 December · No sessions yet this week',
      );
      expect(_dayLabel(tester, 0), 'Monday, today');
      for (var i = 1; i < 7; i++) {
        expect(_dayLabel(tester, i), isNot(contains('done')));
      }
      handle.dispose();
    });
  });

  group('My routines', () {
    testWidgets('each routine with its exercises; tapping one opens it in '
        'the builder; New opens an empty builder', (tester) async {
      useScreen(tester, tallScreen);
      final a = await storeRoutine(store, 'Physio plan, morning', [
        'wall_slide',
        'split_squat',
        'wall_slide',
        'split_squat',
      ], at: DateTime(2026, 12, 1));
      await storeRoutine(store, 'Evening legs', [
        'split_squat',
      ], at: DateTime(2026, 12, 2));
      final container = await pumpHome(tester);
      expect(_key('no_routines'), findsNothing);
      // Most recently saved first.
      final names = [
        for (final e
            in find.textContaining(RegExp(r'^(Physio|Evening)')).evaluate())
          (e.widget as Text).data,
      ];
      expect(names, ['Evening legs', 'Physio plan, morning']);
      expect(find.text('Wall slide, split squat and 2 more'), findsOneWidget);
      expect(find.text('Split squat'), findsOneWidget);

      await tapKey(tester, 'routine_${a.id}');
      expect(locationOf(container), Routes.routine(a.id));
      expect(find.text('Edit routine'), findsOneWidget);
      await tapKey(tester, 'builder_cancel');

      await tapKey(tester, 'new_routine');
      expect(locationOf(container), Routes.newRoutine);
      expect(find.byType(RoutineBuilderScreen), findsOneWidget);
      expect(find.text('New routine'), findsOneWidget);
    });

    testWidgets('a one-step preset card starts the run straight away, as a '
        'preset (D62)', (tester) async {
      useScreen(tester, tallScreen);
      final container = await pumpHome(tester);
      await tapKey(tester, 'preset_lower_body');
      expect(locationOf(container), Routes.run);
      final request = tester
          .widget<RoutineRunScreen>(find.byType(RoutineRunScreen))
          .request;
      expect(request.presetId, 'lower_body');
      expect(request.single, isFalse);
      expect(request.routine.name, 'Lower body');
    });

    testWidgets('a preset card of two steps opens Ready for that preset '
        '(D62, R7)', (tester) async {
      useScreen(tester, tallScreen);
      final container = await pumpHome(tester);
      await tester.ensureVisible(_key('preset_full_routine'));
      await tapKey(tester, 'preset_full_routine');
      expect(locationOf(container), Routes.ready);
      final request = tester
          .widget<RoutineReadyScreen>(find.byType(RoutineReadyScreen))
          .request;
      expect(request.presetId, 'full_routine');
      expect(request.routine.name, 'Full routine');
      expect(find.byType(RoutineBuilderScreen), findsNothing);
    });

    testWidgets('a preset card\'s Edit opens the preset in the builder '
        '(D62)', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      final container = await pumpHome(tester);
      expect(
        tester.getSemantics(_key('preset_edit_lower_body')),
        isSemantics(
          tooltip: 'Edit Lower body',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await tapKey(tester, 'preset_edit_lower_body');
      expect(locationOf(container), Routes.preset('lower_body'));
      expect(find.byType(RoutineBuilderScreen), findsOneWidget);
      expect(find.text('Preset'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('many routines: the list scrolls to the last one', (
      tester,
    ) async {
      useScreen(tester, const Size(390, 844));
      for (var i = 0; i < 8; i++) {
        await storeRoutine(store, 'Routine $i', [
          'wall_slide',
        ], at: DateTime(2026, 12, 1, i));
      }
      await pumpHome(tester);
      // Oldest saved is last.
      final last = find.text('Routine 0');
      await expectReachable(tester, last);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('delete all my data empties Home: no routines, no sessions', (
    tester,
  ) async {
    useScreen(tester, tallScreen);
    final routine = await storeRoutine(store, 'Mine', [
      'wall_slide',
    ], at: DateTime(2026, 12, 1));
    await storeRoutineRun(store, routine, at: DateTime(2026, 12, 9, 7));
    final container = await pumpHome(tester);
    expect(_key('routine_${routine.id}'), findsOneWidget);
    await tapKey(tester, 'open_about');
    await tapKey(tester, 'delete_all');
    await tapText(tester, 'Delete');
    await tapText(tester, 'I understand');
    // The first-run intro shows again after the disclaimer (D62).
    await tapKey(tester, 'intro_skip');
    expect(locationOf(container), Routes.home);
    expect(_key('routine_${routine.id}'), findsNothing);
    expect(_key('no_routines'), findsOneWidget);
    expect(
      _textOf(tester, _key('home_date_line')),
      '10 December · No sessions yet this week',
    );
    expect(_textOf(tester, _key('routine_card_name')), 'Upper body');
  });

  group('layout at 390 × 844 (D54)', () {
    Future<void> twoRoutines() async {
      await storeRoutine(store, 'Physio plan, morning', [
        'wall_slide',
        'split_squat',
      ], at: DateTime(2026, 12, 1));
      await storeRoutine(store, 'Evening legs', [
        'split_squat',
      ], at: DateTime(2026, 12, 2));
    }

    testWidgets('with two saved routines everything fits above the tab bar '
        'without scrolling, with no overflow (iPhone safe areas, Manrope)', (
      tester,
    ) async {
      // The test font draws every glyph a full em wide, so names wrap that
      // never wrap on the phone; this check measures with the app's font.
      await tester.runAsync(() async {
        await (FontLoader(Fonts.manrope)
              ..addFont(rootBundle.load('assets/fonts/Manrope-Variable.ttf')))
            .load();
      });
      useScreen(tester, const Size(390, 844));
      // A 390 × 844 iPhone: status bar and home indicator.
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      addTearDown(tester.view.resetPadding);
      await twoRoutines();
      await pumpHome(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        0,
      );
      final tabTop = tester.getTopLeft(_key('tab_bar')).dy;
      for (final f in [
        _key('routine_card_start'),
        _key('preset_full_routine'),
        _key('new_routine'),
        find.byType(FigureListRow).first,
        find.byType(FigureListRow).last,
      ]) {
        expect(f, findsOneWidget);
        expect(tester.getBottomLeft(f).dy, lessThanOrEqualTo(tabTop));
      }
      expectNoClippedText(tester);
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('never clips or overflows at text scale $scale', (
        tester,
      ) async {
        useScreen(tester, const Size(390, 844), textScale: scale);
        await twoRoutines();
        await pumpHome(tester);
        await expectPageReadable(tester);
        // In page order: the check only scrolls down.
        await expectReachable(tester, _key('routine_card_start'));
        await expectReachable(tester, _key('preset_full_routine'));
        await expectReachable(tester, _key('new_routine'));
        await expectReachable(tester, find.text('Physio plan, morning'));
      });
    }
  });
}
