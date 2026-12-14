import 'dart:ui' show SemanticsFlags, Tristate;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/widgets/rep_row.dart';
import 'package:posture_coach/features/history/history_empty.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/history_view.dart';
import 'package:posture_coach/features/history/routine_run_repository.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../../support/accessibility.dart';
import '../../support/routine_data.dart';
import '../../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

/// Wednesday 9 Dec 2026, noon.
final _now = DateTime(2026, 12, 9, 12);
final _clock = clockProvider.overrideWithValue(() => _now);

String _textOf(WidgetTester tester, Finder f) => tester.widget<Text>(f).data!;

/// The runs of `History.html`, one per end state, plus one in progress.
final class _Runs {
  late int morning, single, evening, upper, old, now;
}

/// A wall slide set at [at], one rep per item of [flags].
CompletedSet _wall(DateTime at, List<List<String>> flags) =>
    testSet('wall_slide', name: 'Wall slide', at: at, flags: flags);

/// Stores [_Runs] in [store]. Entries made: wall slide 4, split squat 3.
Future<_Runs> _storeRuns(UserDataStore store) async {
  final ids = _Runs();
  CompletedSet wall(DateTime at, List<List<String>> flags) =>
      testSet('wall_slide', name: 'Wall slide', at: at, flags: flags);
  CompletedSet split(DateTime at, List<List<String>> flags) => testSet(
    'split_squat',
    name: 'Split squat',
    at: at,
    flags: flags,
    coachedSide: Side.left,
  );

  // This week: Tue 8 Dec, finished, with a partly done and a skipped step.
  final tue = DateTime(2026, 12, 8, 7);
  final morning = await storeRoutine(
    store,
    'Physio plan, morning',
    ['wall_slide', 'split_squat', 'wall_slide', 'split_squat'],
    at: DateTime(2026, 12, 1),
    sets: 2,
  );
  ids.morning = await storeRunWithSteps(
    store,
    morning,
    at: tue,
    steps: [
      (
        StepResult.done,
        [
          wall(tue, [
            [],
            ['uneven_elbow_height'],
            [],
          ]),
          wall(tue, [[], [], []]),
        ],
      ),
      (
        StepResult.partlyDone,
        [
          split(tue, [
            ['partial_depth'],
            [],
          ]),
        ],
      ),
      (StepResult.skipped, []),
      (
        StepResult.done,
        [
          split(tue, [[], []]),
          split(tue, [[], []]),
        ],
      ),
    ],
  );

  // This week: Mon 7 Dec, a single exercise.
  final mon = DateTime(2026, 12, 7, 18);
  ids.single = await storeRunWithSteps(
    store,
    Routine(name: 'Wall slide', steps: [testStep('wall_slide')]),
    at: mon,
    steps: [
      (
        StepResult.done,
        [
          wall(mon, [[], []]),
        ],
      ),
    ],
  );

  // Last week: Thu 3 Dec, ended early after its first step.
  final thu = DateTime(2026, 12, 3, 19);
  final evening = await storeRoutine(store, 'Evening legs', [
    'split_squat',
    'wall_slide',
  ], at: DateTime(2026, 12, 1));
  ids.evening = await storeRunWithSteps(
    store,
    evening,
    at: thu,
    steps: [
      (
        StepResult.done,
        [
          split(thu, [[], []]),
        ],
      ),
    ],
    end: TestRunEnd.endedEarly,
  );

  // Last week: Tue 1 Dec, the app closed during its second step.
  final dec1 = DateTime(2026, 12, 1, 8);
  final upper = await storeRoutine(store, 'Upper body', [
    'wall_slide',
    'wall_slide',
    'wall_slide',
  ], at: DateTime(2026, 12, 1));
  ids.upper = await storeRunWithSteps(
    store,
    upper,
    at: dec1,
    steps: [
      (
        StepResult.done,
        [
          wall(dec1, [[], []]),
        ],
      ),
    ],
    end: TestRunEnd.unfinished,
  );

  // The week of 16 Nov (the week of 23 Nov has none).
  final nov18 = DateTime(2026, 11, 18, 9);
  final old = await storeRoutine(store, 'Old plan', [
    'wall_slide',
  ], at: DateTime(2026, 11, 1));
  ids.old = await storeRunWithSteps(
    store,
    old,
    at: nov18,
    steps: [
      (
        StepResult.done,
        [
          wall(nov18, [
            [],
            ['uneven_elbow_height'],
          ]),
        ],
      ),
    ],
  );

  // In progress now: not listed. Stored last, so closing the unfinished
  // run above does not close it.
  ids.now = await storeRunWithSteps(
    store,
    Routine(name: 'Now', steps: [testStep('wall_slide')]),
    at: DateTime(2026, 12, 9, 11),
    steps: const [],
    end: TestRunEnd.inProgress,
  );
  return ids;
}

/// History's Routines view and the toggle (R5, RO-6).
void main() {
  late InMemoryUserDataStore store;
  late SettingsRepository settings;

  setUp(() {
    store = InMemoryUserDataStore();
    settings = InMemorySettingsRepository(completedOnboarding);
  });

  Future<ProviderContainer> launch(WidgetTester tester) async {
    // A fresh widget tree, as after the app was closed.
    await tester.pumpWidget(const SizedBox());
    return pumpApp(
      tester,
      store: store,
      settings: settings,
      onboarding: await settings.loadOnboarding(),
      overrides: [_clock],
    );
  }

  Future<ProviderContainer> openHistory(WidgetTester tester) async {
    useScreen(tester, tallScreen);
    final container = await launch(tester);
    await tapKey(tester, 'tab-History');
    expect(locationOf(container), Routes.history);
    return container;
  }

  Future<void> expand(WidgetTester tester, int runId) =>
      tapKey(tester, 'run_header_$runId');

  Finder inRun(int runId, Finder f) =>
      find.descendant(of: _key('run_$runId'), matching: f);

  testWidgets('Reduce Motion shows and hides run details in one frame', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final id = (await _storeRuns(store)).morning;
    await openHistory(tester);
    final header = _key('run_header_$id');
    final details = _key('run_steps_$id');
    await tester.tap(header);
    await tester.pump();
    expect(details.hitTestable(), findsOneWidget);
    await tester.tap(header);
    await tester.pump();
    expect(details, findsNothing);
  });

  group('empty', () {
    testWidgets('both views say so with Browse exercises and show no '
        'legend; delete all is on About now (D62)', (tester) async {
      final container = await openHistory(tester);
      expect(_key('runs_empty'), findsOneWidget);
      expect(find.text(routinesEmptyText), findsOneWidget);
      expect(_key('history_view_exercise_history'), findsNothing);
      expect(_key('rep_legend'), findsNothing);
      expect(_key('delete_all'), findsNothing);
      expect(
        find.descendant(
          of: _key('runs_empty'),
          matching: _key('history_browse_exercises'),
        ),
        findsOneWidget,
      );

      await tapKey(tester, 'segment-Exercises');
      expect(_key('history_empty'), findsOneWidget);
      expect(find.text(exercisesEmptyText), findsOneWidget);
      expect(_key('rep_legend'), findsNothing);
      expect(_key('delete_all'), findsNothing);
      await tapKey(tester, 'history_browse_exercises');
      expect(locationOf(container), Routes.exercises);
    });

    testWidgets('Browse exercises in the Routines view opens the Exercises '
        'tab (D62)', (tester) async {
      final container = await openHistory(tester);
      await tapKey(tester, 'history_browse_exercises');
      expect(locationOf(container), Routes.exercises);
      expect(_key('exercises_list'), findsOneWidget);
    });

    testWidgets('a run still in progress is not listed', (tester) async {
      await storeRunWithSteps(
        store,
        Routine(name: 'Now', steps: [testStep('wall_slide')]),
        at: DateTime(2026, 12, 9, 11),
        steps: const [],
        end: TestRunEnd.inProgress,
      );
      await openHistory(tester);
      expect(_key('runs_empty'), findsOneWidget);
      expect(find.text('Now'), findsNothing);
    });
  });

  group('Routines view', () {
    testWidgets('is the first view; each run that is over is a row with its '
        'name and line; the run in progress is left out', (tester) async {
      final ids = await _storeRuns(store);
      await openHistory(tester);
      expect(_key('runs_empty'), findsNothing);
      String line(int id) => _textOf(tester, _key('run_line_$id'));
      expect(
        line(ids.morning),
        'Tue 8 Dec · 3 of 4 exercises with saved sets, 1 skipped',
      );
      // A one-step routine retains the rep detail.
      expect(line(ids.single), 'Mon 7 Dec · 2 of 2 reps without a form cue');
      expect(inRun(ids.single, find.text('Wall slide')), findsOneWidget);
      expect(
        line(ids.evening),
        'Thu 3 Dec · ended early, 1 of 2 exercises with saved sets',
      );
      expect(
        line(ids.upper),
        'Tue 1 Dec · unfinished, 1 of 3 exercises with saved sets',
      );
      // A one-step routine reads as a single exercise does.
      expect(line(ids.old), 'Wed 18 Nov · 1 of 2 reps without a form cue');
      expect(_key('run_${ids.now}'), findsNothing);
      expect(find.text('Now'), findsNothing);
      // Collapsed at first: no steps shown.
      expect(_key('run_${ids.morning}_step_0'), findsNothing);
      expect(_key('rep_legend'), findsOneWidget);
    });

    testWidgets('grouped by week, newest first: This week, Last week, then '
        'the date range; empty weeks get no heading', (tester) async {
      final ids = await _storeRuns(store);
      await openHistory(tester);
      final thisWeek = find.text('This week');
      final lastWeek = find.text('Last week');
      final nov = find.text('16 – 22 Nov');
      for (final f in [thisWeek, lastWeek, nov]) {
        expect(f, findsOneWidget);
      }
      expect(find.text('23 – 29 Nov'), findsNothing);
      double y(Finder f) => tester.getTopLeft(f).dy;
      final order = [
        thisWeek,
        _key('run_${ids.morning}'),
        _key('run_${ids.single}'),
        lastWeek,
        _key('run_${ids.evening}'),
        _key('run_${ids.upper}'),
        nov,
        _key('run_${ids.old}'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(y(order[i - 1]), lessThan(y(order[i])), reason: '$i');
      }
    });

    testWidgets('expanding a run lists its steps with dose and rep bar, '
        'or why there is none (every step outcome)', (tester) async {
      final ids = await _storeRuns(store);
      await openHistory(tester);
      for (final id in [ids.morning, ids.evening, ids.upper]) {
        await expand(tester, id);
      }
      String step(int run, int i) => tester
          .widgetList<Text>(
            find.descendant(
              of: _key('run_${run}_step_$i'),
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data)
          .join(' | ');

      expect(
        step(ids.morning, 0),
        'Wall slide | 2 × 10 · 5 of 6 reps without a form cue',
      );
      // Partly done: fewer sets than the dose; the camera's side (D29).
      expect(
        step(ids.morning, 1),
        'Split squat | 1 of 2 sets · left 1 of 2 reps without a form cue',
      );
      expect(step(ids.morning, 2), 'Wall slide | Skipped');
      expect(
        step(ids.morning, 3),
        'Split squat | 2 × 10 each side · left 4 of 4 reps without a form '
        'cue',
      );
      expect(step(ids.evening, 1), 'Wall slide | Not reached');
      expect(step(ids.upper, 1), 'Wall slide | Ended before a set was saved');
      expect(step(ids.upper, 2), 'Wall slide | Not reached');

      // One bar per step with reps, with the counts of its entry.
      final bars = tester
          .widgetList<RepBar>(
            find.descendant(
              of: _key('run_${ids.morning}'),
              matching: find.byType(RepBar),
            ),
          )
          .map((b) => (b.withoutCue, b.withCue))
          .toList();
      expect(bars, [(5, 1), (1, 1), (4, 0)]);
      expect(
        find.descendant(
          of: _key('run_${ids.evening}_step_1'),
          matching: find.byType(RepBar),
        ),
        findsNothing,
      );

      // Rep bars sit on the white inset, not the grey row: the amber
      // outline reaches 3:1 only on white (U1).
      final inset = tester.widget<DecoratedBox>(
        _key('run_steps_${ids.morning}'),
      );
      expect(
        (inset.decoration as BoxDecoration).color,
        Theme.of(
          tester.element(_key('run_steps_${ids.morning}')),
        ).colorScheme.surface,
      );
      expect(
        find.descendant(
          of: _key('run_steps_${ids.morning}'),
          matching: find.byType(RepBar),
        ),
        findsNWidgets(3),
      );

      // Collapsing hides them again.
      await expand(tester, ids.morning);
      expect(_key('run_${ids.morning}_step_0'), findsNothing);
    });

    testWidgets('the run header is one button announced as collapsed or '
        'expanded', (tester) async {
      final handle = tester.ensureSemantics();
      final ids = await _storeRuns(store);
      await openHistory(tester);
      final header = _key('run_header_${ids.morning}');
      expect(tester.getSemantics(header).flagsCollection.isButton, isTrue);
      expect(
        tester.getSemantics(header).flagsCollection.isExpanded,
        Tristate.isFalse,
      );
      await expand(tester, ids.morning);
      expect(tester.getSemantics(header).flagsCollection.isButton, isTrue);
      expect(
        tester.getSemantics(header).flagsCollection.isExpanded,
        Tristate.isTrue,
      );
      // Lines are read with a comma, not the dot (R4's note).
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^Physio plan, morning\nTue 8 Dec, 3 of 4 exercises with saved sets, 1 skipped',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'2 × 10, 5 of 6 reps without a form cue'),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('·')), findsNothing);
      // The bar's text alternative: counts only.
      expect(
        find.bySemanticsLabel('5 reps without a form cue, 1 with one'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('a renamed or deleted routine keeps the name it ran under', (
      tester,
    ) async {
      final routine = await storeRoutine(store, 'Before', [
        'wall_slide',
      ], at: DateTime(2026, 12, 1));
      final id = await storeRunWithSteps(
        store,
        routine,
        at: DateTime(2026, 12, 8, 7),
        // A saved set: a run without one is not listed (9 Dec).
        steps: [
          (
            StepResult.done,
            [
              _wall(DateTime(2026, 12, 8, 7), [[], []]),
            ],
          ),
        ],
      );
      await store.routines.delete(routine.id);
      await openHistory(tester);
      expect(inRun(id, find.text('Before')), findsOneWidget);
      expect(
        _textOf(tester, _key('run_line_$id')),
        'Tue 8 Dec · 2 of 2 reps without a form cue',
      );
    });

    testWidgets('a run with no saved set is not listed, however it ended; '
        'one with a set is, even unfinished (developer\'s decision, 9 Dec)', (
      tester,
    ) async {
      final routine = await storeRoutine(store, 'Mixed', [
        'wall_slide',
        'split_squat',
      ], at: DateTime(2026, 12, 1));
      final day = DateTime(2026, 12, 8, 7);
      final hidden = [
        // Every step skipped, then finished.
        await storeRunWithSteps(
          store,
          routine,
          at: day,
          steps: [
            (StepResult.skipped, const []),
            (StepResult.skipped, const []),
          ],
        ),
        // Ended early before any set was saved (End routine mid-set).
        await storeRunWithSteps(
          store,
          routine,
          at: day,
          steps: const [],
          end: TestRunEnd.endedEarly,
        ),
        // The app closed mid-set: unfinished, no set saved.
        await storeRunWithSteps(
          store,
          routine,
          at: day,
          steps: const [],
          end: TestRunEnd.unfinished,
        ),
      ];
      final shown = await storeRunWithSteps(
        store,
        routine,
        at: day.add(const Duration(hours: 1)),
        steps: [
          (
            StepResult.partlyDone,
            [
              _wall(day, [[]]),
            ],
          ),
        ],
        end: TestRunEnd.unfinished,
      );
      // Seeded last: storing an unfinished run closes runs in progress.
      // Still in progress, with a set: listed only once it is over.
      hidden.add(
        await storeRunWithSteps(
          store,
          routine,
          at: day,
          steps: [
            (
              StepResult.done,
              [
                _wall(day, [[]]),
              ],
            ),
          ],
          end: TestRunEnd.inProgress,
        ),
      );
      // All stay stored: hidden, not deleted (Home still reads them).
      expect(await store.routineRuns.runs(), hasLength(5));
      await openHistory(tester);
      for (final id in hidden) {
        expect(_key('run_line_$id'), findsNothing, reason: 'run $id');
      }
      expect(_key('run_line_$shown'), findsOneWidget);
    });

    testWidgets('a single exercise is not listed; a one-step routine of '
        'the same exercise is (D57)', (tester) async {
      final day = DateTime(2026, 12, 8, 7);
      final steps = [
        (
          StepResult.done,
          [
            _wall(day, [[], []]),
          ],
        ),
      ];
      final single = await storeRunWithSteps(
        store,
        Routine(name: 'Wall slide', steps: [testStep('wall_slide')]),
        at: day,
        steps: steps,
        single: true,
      );
      final routine = await storeRunWithSteps(
        store,
        Routine(name: 'Wall slide', steps: [testStep('wall_slide')]),
        at: day,
        steps: steps,
      );
      await openHistory(tester);
      expect(_key('run_line_$single'), findsNothing);
      expect(_key('run_line_$routine'), findsOneWidget);
    });

    testWidgets(
      'only single exercises: the shortcut opens Exercises and remembers it '
      'at large text (D57)',
      (tester) async {
        final day = DateTime(2026, 12, 8, 7);
        await storeRunWithSteps(
          store,
          Routine(name: 'Wall slide', steps: [testStep('wall_slide')]),
          at: day,
          steps: [
            (
              StepResult.done,
              [
                _wall(day, [[], []]),
              ],
            ),
          ],
          single: true,
        );
        useScreen(tester, smallPhone, textScale: 3);
        final container = await launch(tester);
        await tapKey(tester, 'tab-History');
        await expectPageReadable(tester);
        final action = _key('history_view_exercise_history');
        await expectReachable(tester, action);
        expect(find.text('View exercise history'), findsOneWidget);
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.history);
        expect(await settings.loadHistoryView(), HistoryView.exercises);
        expect(_key('runs_empty'), findsNothing);
        await expectPageReadable(tester);
        await openHistory(tester);
        expect(find.text('Wall slide'), findsWidgets);
        expect(_key('history_empty'), findsNothing);
      },
    );

    testWidgets('only runs with no saved set: the empty state', (tester) async {
      final routine = await storeRoutine(store, 'Empty', [
        'wall_slide',
      ], at: DateTime(2026, 12, 1));
      await storeRunWithSteps(
        store,
        routine,
        at: DateTime(2026, 12, 8, 7),
        steps: [(StepResult.skipped, const [])],
      );
      await openHistory(tester);
      expect(_key('runs_empty'), findsOneWidget);
    });

    testWidgets('a read error says so and Try again reads again', (
      tester,
    ) async {
      final failing = _FailingRuns(store.routineRuns);
      useScreen(tester, tallScreen);
      await pumpApp(
        tester,
        store: store,
        settings: settings,
        overrides: [
          _clock,
          routineRunRepositoryProvider.overrideWithValue(failing),
        ],
      );
      await tapKey(tester, 'tab-History');
      expect(find.text("Your history couldn't be read."), findsOneWidget);
      failing.fail = false;
      await tapText(tester, 'Try again');
      expect(_key('runs_empty'), findsOneWidget);
    });
  });

  group('both views show the same stored runs (RO-6)', () {
    testWidgets('every entry a run made is in the Exercises view, per '
        'exercise', (tester) async {
      await _storeRuns(store);
      await openHistory(tester);
      await tapKey(tester, 'segment-Exercises');
      final entries = await store.exerciseHistory.entries();
      expect(entries, hasLength(7));
      for (final e in entries) {
        expect(_key('entry_${e.id}'), findsOneWidget, reason: '${e.id}');
      }
      expect(
        find.descendant(
          of: _key('history_section_wall_slide'),
          matching: find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('entry_'),
          ),
        ),
        findsNWidgets(4),
      );
      expect(
        find.descendant(
          of: _key('history_section_split_squat'),
          matching: find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('entry_'),
          ),
        ),
        findsNWidgets(3),
      );
      await tester.scrollUntilVisible(_key('rep_legend'), 200);
      expect(_key('rep_legend'), findsOneWidget);
    });
  });

  group('the toggle (R5)', () {
    testWidgets('remembers the last choice after the app is closed', (
      tester,
    ) async {
      await openHistory(tester);
      await tapKey(tester, 'segment-Exercises');
      expect(_key('history_empty'), findsOneWidget);
      expect(await settings.loadHistoryView(), HistoryView.exercises);

      await launch(tester);
      await tapKey(tester, 'tab-History');
      expect(_key('history_empty'), findsOneWidget);
      expect(_key('runs_empty'), findsNothing);

      await tapKey(tester, 'segment-Routines');
      await launch(tester);
      await tapKey(tester, 'tab-History');
      expect(_key('runs_empty'), findsOneWidget);
    });

    testWidgets('the selected view is announced as selected', (tester) async {
      final handle = tester.ensureSemantics();
      await openHistory(tester);
      SemanticsFlags flags(String key) =>
          tester.getSemantics(_key(key)).flagsCollection;
      expect(flags('segment-Routines').isButton, isTrue);
      expect(flags('segment-Routines').isSelected, Tristate.isTrue);
      expect(flags('segment-Exercises').isSelected, Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('delete all empties both views and resets the toggle to '
        'Routines (HE-3)', (tester) async {
      await _storeRuns(store);
      final container = await openHistory(tester);
      await tapKey(tester, 'segment-Exercises');
      // From About since D62.
      await tapKey(tester, 'tab-Home');
      await tapKey(tester, 'open_about');
      await scrollAndTap(tester, _key('delete_all'));
      await tapText(tester, 'Delete');
      expect(locationOf(container), Routes.disclaimer);
      expect(await store.routineRuns.runs(), isEmpty);
      expect(await settings.loadHistoryView(), HistoryView.routines);

      await tapText(tester, disclaimerAccept);
      await tapKey(tester, 'intro_skip');
      await tapKey(tester, 'tab-History');
      expect(_key('runs_empty'), findsOneWidget);
      await tapKey(tester, 'segment-Exercises');
      expect(_key('history_empty'), findsOneWidget);
    });
  });

  group('accessibility (NF-8)', () {
    Future<void> openExpanded(WidgetTester tester) async {
      final ids = await _storeRuns(store);
      await launch(tester);
      await scrollAndTap(tester, _key('tab-History'));
      for (final id in [
        ids.morning,
        ids.single,
        ids.evening,
        ids.upper,
        ids.old,
      ]) {
        await scrollAndTap(tester, _key('run_header_$id'));
      }
    }

    testWidgets(
      'every run expanded: tap targets, labels and contrast',
      (tester) async {
        useScreen(tester, tallScreen);
        await openExpanded(tester);
        await expectMeetsGuidelines(tester);
      },
      variant: TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('every run expanded on a small phone at text scale $scale: '
          'nothing clipped, the legend reachable', (tester) async {
        useScreen(tester, smallPhone, textScale: scale);
        await openExpanded(tester);
        await expectPageReadable(tester);
        // In page order: the check only scrolls down.
        await expectReachable(tester, _key('segment-Exercises'));
        await expectReachable(tester, find.text('With a form cue'));
      });
    }

    testWidgets('week headings are headings', (tester) async {
      final handle = tester.ensureSemantics();
      await _storeRuns(store);
      await openHistory(tester);
      for (final title in [
        'History',
        'This week',
        'Last week',
        '16 – 22 Nov',
      ]) {
        expect(
          tester
              .getSemantics(
                find.descendant(
                  of: _key('history_list'),
                  matching: find.text(title),
                ),
              )
              .flagsCollection
              .isHeader,
          isTrue,
          reason: title,
        );
      }
      handle.dispose();
    });
  });
}

/// Runs that fail to read until [fail] is cleared.
final class _FailingRuns implements RoutineRunRepository {
  _FailingRuns(this._inner);

  final RoutineRunRepository _inner;
  var fail = true;

  @override
  Future<List<StoredRun>> runs() async {
    if (fail) throw Exception('database locked');
    return _inner.runs();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
