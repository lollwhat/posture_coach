import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/widgets/app_dialog.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/coaching/run_countdown.dart';
import 'package:posture_coach/features/history/exercise_history_repository.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/routine_run_repository.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/home/home_screen.dart';
import 'package:posture_coach/features/routines/run_change_over.dart';
import 'package:posture_coach/features/routines/run_summary_view.dart';

import '../../support/accessibility.dart';
import '../../support/coaching_run_driver.dart';
import '../../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

/// Taps the dialog's [label] button (the change-over has its own
/// 'End routine' text button behind the dialog).
Future<void> _confirm(WidgetTester tester, String label) async {
  final button = find.descendant(
    of: find.byType(AppDialog),
    matching: find.text(label),
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// History whose every save fails (a full disk).
final class _FailingHistory implements ExerciseHistoryRepository {
  final _inner = InMemoryExerciseHistory();

  @override
  Future<int> startEntry(CompletedSet firstSet) async =>
      throw Exception('disk full');

  @override
  Future<void> addSet(int entryId, CompletedSet set) async =>
      throw Exception('disk full');

  @override
  Future<void> addOtherSide(int entryId, SelfReportedSide other) async =>
      throw Exception('disk full');

  @override
  Future<void> addSecondSide(int entryId, CompletedSet second) async =>
      throw Exception('disk full');

  @override
  Future<void> finishEntry(int entryId, DateTime at) async =>
      throw Exception('disk full');

  @override
  Future<void> rateEntry(int entryId, FeelRating rating) async =>
      throw Exception('disk full');

  @override
  Future<List<ExerciseEntry>> entries() => _inner.entries();

  @override
  Future<ExerciseEntry?> latestFinishedEntry(String exerciseId) =>
      _inner.latestFinishedEntry(exerciseId);
}

Future<StoredRun> _onlyRun(UserDataStore store) async =>
    (await store.routineRuns.runs()).single;

/// The routine runner (R3, D51, RO-4): change-overs, coaching each step,
/// skip, pause, end early, leaving the app, the turn card, the routine
/// summary, and the run stored through R2.
void main() {
  const warning =
      "The camera is off. If you leave this set now, its reps won't be saved.";
  final partial = wallSlideLiveTake
      .take(wallSlideLiveTake.length ~/ 2)
      .toList();
  const kept = 'Saved sets are kept.';
  const loss = "Reps in this unfinished set won't be saved.";
  const remaining = 'Exercises you haven’t started are marked as not reached.';
  for (final single in [true, false]) {
    testWidgets('end mid-set warns about counted reps, single=$single', (
      tester,
    ) async {
      final store = InMemoryUserDataStore();
      final run = CoachingRunDriver(tester);
      if (single) {
        await run.openExercise(store: store);
        await run.start();
      } else {
        useScreen(tester, const Size(375, 667), textScale: 3);
        await run.openRoutine(['wall_slide', 'split_squat'], store: store);
        await run.startStep();
      }
      await run.setUpAndPlay(take: partial);
      expect(tester.widget<Text>(_key('count')).data, isNot('0'));
      await tapKey(tester, 'live-pause');
      expect(find.text(warning), findsOneWidget);
      await tapKey(tester, 'pause-end');
      expect(
        find.text(single ? '$kept $loss' : '$kept $loss $remaining'),
        findsOneWidget,
      );
      await _confirm(tester, single ? 'End exercise' : 'End routine');
      expect((await _onlyRun(store)).status, RunStatus.endedEarly);
      expect(await store.exerciseHistory.entries(), isEmpty);
    });
  }

  testWidgets(
    'end in set two keeps set one and warns only about the open set',
    (tester) async {
      final store = InMemoryUserDataStore();
      final run = CoachingRunDriver(tester);
      await run.openExercise(sets: 2, store: store);
      await run.start();
      await run.setUpAndPlay();
      await run.startNow();
      await run.play(take: partial);
      await tapKey(tester, 'live-pause');
      expect(find.text(warning), findsOneWidget);
      await tapKey(tester, 'pause-end');
      expect(find.text('$kept $loss'), findsOneWidget);
      await _confirm(tester, 'End exercise');
      expect((await store.exerciseHistory.entries()).single.sets, hasLength(1));
    },
  );

  testWidgets('standalone Back protects pending reps through pause and setup', (
    tester,
  ) async {
    final run = CoachingRunDriver(tester);
    await run.openExercise();
    await run.start();
    await run.setUpAndPlay(take: partial);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(warning), findsOneWidget);
    expect(run.source.running, isFalse);
    await tapText(tester, 'Resume');
    expect(find.text('Set up'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(warning), findsOneWidget);
    expect(run.source.starts, 1);
  });

  testWidgets('standalone Back before any rep still leaves', (tester) async {
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise();
    await run.start();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(_key('pause-sheet'), findsNothing);
  });

  for (final action in [
    'Skip this exercise',
    'Next exercise',
    'Finish routine',
  ]) {
    testWidgets(
      'pause warns before $action and does not carry the warning forward',
      (tester) async {
        final handle = tester.ensureSemantics();
        final store = InMemoryUserDataStore();
        final run = CoachingRunDriver(tester);
        final firstSet = action == 'Skip this exercise';
        final lastStep = action == 'Finish routine';
        await run.openRoutine(
          ['wall_slide', if (!lastStep) 'split_squat'],
          sets: 2,
          store: store,
        );
        await run.startStep();
        if (firstSet) {
          await run.setUpAndPlay(take: partial);
        } else {
          await run.setUpAndPlay();
          await run.startNow();
          await run.play(take: partial);
        }
        await tapKey(tester, 'live-pause');
        expect(find.text(warning), findsOneWidget);
        expect(find.bySemanticsLabel(warning), findsOneWidget);
        await tapText(tester, action);
        if (lastStep) {
          expect(find.byType(RoutineSummaryView), findsOneWidget);
        } else {
          expect(find.byType(ChangeOverView), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(_key('pause-sheet'), findsOneWidget);
          expect(find.text(warning), findsNothing);
        }
        expect(
          (await _onlyRun(store)).steps.first.entry?.sets.length ?? 0,
          firstSet ? 0 : 1,
        );
        handle.dispose();
      },
    );
  }

  testWidgets('a two-step routine end to end: change-over, coaching, turn '
      'card, routine summary, and the run stored (R3, RO-4)', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openRoutine([
      'wall_slide',
      'split_squat',
    ], store: store);
    expect(locationOf(container), Routes.run);

    // The first change-over: no countdown, no turn card, the next one named.
    expect(find.byType(ChangeOverView), findsOneWidget);
    expect(find.text('Exercise 1 of 2'), findsOneWidget);
    expect(_key('change-over-rest'), findsNothing);
    expect(_key('change-over-turn'), findsNothing);
    expect(
      find.text('Back against the wall, facing the phone'),
      findsOneWidget,
    );
    expect(find.text('Then Split squat, last of 2'), findsOneWidget);
    expect(run.sources, isEmpty);
    // Stored as soon as it starts, in progress.
    expect((await _onlyRun(store)).status, RunStatus.inProgress);
    // A routine, not a single exercise (D57).
    expect((await _onlyRun(store)).single, isFalse);

    await run.startStep();
    await run.setUpAndPlay();
    expect(find.text('10 reps'), findsOneWidget);
    // D58: the next step's rest runs on the last set summary at once.
    expect(find.text('Next: Split squat, in 0:30'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Next: Split squat, in 0:27'), findsOneWidget);
    await run.leaveSummary();

    // The second change-over: the view changes, so the turn card shows;
    // the rest is over, so there is no second countdown.
    expect(find.text('Exercise 2 of 2'), findsOneWidget);
    expect(_key('change-over-turn'), findsOneWidget);
    expect(
      find.text('Left side toward phone, left foot forward'),
      findsOneWidget,
    );
    expect(
      find.text('The left leg is tracked. Do the right leg at your own pace.'),
      findsOneWidget,
    );
    expect(_key('change-over-positioning'), findsNothing);
    expect(_key('change-over-rest'), findsNothing);
    expect(_key('change-over-then'), findsNothing);

    await run.startStep();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'other-side-done');
    await tapText(tester, 'See summary');

    expect(find.byType(RoutineSummaryView), findsOneWidget);
    expect(find.text('Morning'), findsOneWidget);
    expect(find.textContaining('Finished'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Wall slide'), findsOneWidget);
    expect(find.text('Split squat'), findsOneWidget);
    expect(
      find.textContaining('right side (self-reported): done'),
      findsOneWidget,
    );
    // The take's reps 7, 8 and 9 had the uneven elbow cue.
    expect(
      find.textContaining('10 of 10 reps without a form cue'),
      findsNothing,
    );
    expect(
      find.textContaining('7 of 10 reps without a form cue'),
      findsOneWidget,
    );
    expect(_key('routine-summary-cue'), findsOneWidget);
    expect(
      tester.widget<Text>(_key('routine-summary-cue')).data,
      contains('on 3 reps of Wall slide'),
    );
    expect(_key('routine-summary-stop-note'), findsOneWidget);
    expect(find.text(painNoteText), findsOneWidget);

    final stored = await _onlyRun(store);
    expect(stored.status, RunStatus.finished);
    expect(stored.routineName, 'Morning');
    expect(stored.steps[0].outcome?.result, StepResult.done);
    expect(stored.steps[0].entry?.sets.single.reps, hasLength(10));
    expect(stored.steps[0].entry?.isFinished, isTrue);
    // Stopped before its target: partly done, with its entry.
    expect(stored.steps[1].outcome?.result, StepResult.partlyDone);
    expect(stored.steps[1].entry?.exerciseId, 'split_squat');
    expect(stored.steps[1].entry?.isFinished, isTrue);

    useScreen(tester, smallPhone, textScale: 3);
    await tester.pumpAndSettle();
    await expectPageReadable(tester);
    await tester.scrollUntilVisible(
      find.textContaining('right side (self-reported): done'),
      100,
    );
    expectNoClippedText(tester);
    await scrollAndTap(tester, _key('routine-summary-done'));
    expect(locationOf(container), Routes.home);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('no turn card when the view stays the same', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'wall_slide']);
    await run.startStep();
    await run.setUpAndPlay();
    await run.leaveSummary();
    expect(find.text('Exercise 2 of 2'), findsOneWidget);
    expect(_key('change-over-turn'), findsNothing);
  });

  testWidgets('the rest on the last set summary ends by itself and opens '
      'the next change-over, which waits for Start now (D58)', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'wall_slide']);
    await run.startStep();
    await run.setUpAndPlay();
    await tester.pump(const Duration(seconds: 30));
    await run.settleLoad();
    expect(find.byType(ChangeOverView), findsOneWidget);
    expect(find.text('Exercise 2 of 2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    expect(find.byType(ChangeOverView), findsOneWidget);
    await run.startStep();
    expect(find.text('Set up'), findsOneWidget);
  });

  testWidgets('skip at a change-over, then End routine from the pause '
      'sheet: skipped, partly done without an entry, not reached', (
    tester,
  ) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openRoutine([
      'wall_slide',
      'split_squat',
      'wall_slide',
    ], store: store);

    await tester.pump(ChangeOverView.tapGuard);
    await tapKey(tester, 'change-over-skip');
    expect(find.text('Exercise 2 of 3'), findsOneWidget);

    await run.startStep();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    expect(run.source.running, isTrue);
    await tapKey(tester, 'live-pause');
    expect(_key('pause-sheet'), findsOneWidget);
    expect(run.source.running, isFalse);
    expect(find.text('Skip this exercise'), findsOneWidget);

    await tapKey(tester, 'pause-end');
    expect(find.text('End the routine?'), findsOneWidget);
    expect(find.text('$kept $remaining'), findsOneWidget);
    await _confirm(tester, 'End routine');

    expect(find.byType(RoutineSummaryView), findsOneWidget);
    expect(
      tester.widget<Text>(_key('routine-summary-date')).data,
      startsWith('Ended'),
    );
    expect(find.text('0 / 3'), findsOneWidget);
    expect(find.text('Skipped'), findsOneWidget);
    expect(find.text('Ended before a set was saved'), findsOneWidget);
    expect(find.text('Not reached'), findsOneWidget);
    expect(_key('routine-summary-cue'), findsNothing);

    final stored = await _onlyRun(store);
    expect(stored.status, RunStatus.endedEarly);
    expect(
      [for (final s in stored.steps) s.outcome],
      [
        StepOutcome(StepResult.skipped),
        StepOutcome(StepResult.partlyDone),
        StepOutcome(StepResult.notReached),
      ],
    );
    expect(await store.exerciseHistory.entries(), isEmpty);
  });

  testWidgets('End routine at a change-over asks first; cancelling keeps '
      'the run going', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat'], store: store);
    await tapKey(tester, 'change-over-end');
    expect(find.text('End the routine?'), findsOneWidget);
    expect(find.text('$kept $remaining'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(find.byType(ChangeOverView), findsOneWidget);
    expect((await _onlyRun(store)).status, RunStatus.inProgress);

    await tapKey(tester, 'change-over-end');
    await _confirm(tester, 'End routine');
    final stored = await _onlyRun(store);
    expect(stored.status, RunStatus.endedEarly);
    expect(
      [for (final s in stored.steps) s.outcome?.result],
      [StepResult.notReached, StepResult.notReached],
    );
  });

  testWidgets('pause and resume: the camera stops, Resume re-runs the setup, '
      'and the reps so far are kept', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat']);
    await run.startStep();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    // Half the take: some reps counted.
    final half = wallSlideLiveTake.length ~/ 2;
    for (final f in wallSlideLiveTake.take(half)) {
      run.source.emit(f.timestamp, f);
    }
    await tester.pump();
    final countBefore = tester.widget<Text>(_key('count')).data;
    expect(countBefore, isNot('0'));

    await tapKey(tester, 'live-pause');
    expect(run.source.running, isFalse);
    expect(run.source.starts, 1);
    await tapText(tester, 'Resume');
    expect(_key('pause-sheet'), findsNothing);
    // Setup again before counting.
    expect(find.text('Set up'), findsOneWidget);
    expect(run.source.running, isFalse);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    expect(run.source.starts, 2);
    expect(run.sources, hasLength(1));
    expect(tester.widget<Text>(_key('count')).data, countBefore);
  });

  testWidgets('leaving the app pauses the run; coming back shows the pause '
      'sheet with the camera off', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat']);
    await run.startStep();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    expect(run.source.running, isTrue);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(run.source.running, isFalse);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(_key('pause-sheet'), findsOneWidget);
    expect(run.source.running, isFalse);
    await tapText(tester, 'Resume');
    expect(find.text('Set up'), findsOneWidget);
  });

  testWidgets('the camera permission prompt (inactive only) does not pause '
      'the run', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat']);
    await run.startStep();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_key('pause-sheet'), findsNothing);
  });

  testWidgets(
    'ending during rest keeps the completed set without a loss warning',
    (tester) async {
      final store = InMemoryUserDataStore();
      final run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide', 'split_squat'], store: store);
      await run.startStep();
      await run.setUpAndPlay();
      expect(find.text('Next: Split squat, in 0:30'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(warning), findsNothing);
      await tapKey(tester, 'pause-end');
      expect(find.text('$kept $remaining'), findsOneWidget);
      await _confirm(tester, 'End routine');
      expect((await store.exerciseHistory.entries()).single.sets, hasLength(1));
    },
  );

  testWidgets('a paused run stops the rest on the summary', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'wall_slide']);
    await run.startStep();
    await run.setUpAndPlay();
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    // Away for 40 s: no frames are drawn while hidden, so the countdown
    // must stop without waiting for a rebuild.
    await tester.pump(const Duration(seconds: 40));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(_key('pause-sheet'), findsOneWidget);
    expect(find.text('Next: Wall slide, in 0:30'), findsOneWidget);
    await tapText(tester, 'Resume');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Next: Wall slide, in 0:29'), findsOneWidget);
  });

  testWidgets('Back in a routine pauses instead of leaving', (tester) async {
    final run = CoachingRunDriver(tester);
    final container = await run.openRoutine(['wall_slide', 'split_squat']);
    await run.startStep();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.run);
    expect(_key('pause-sheet'), findsOneWidget);
  });

  group('skip is only allowed before a set is stored (R1)', () {
    testWidgets('before any set: Skip this exercise skips the step', (
      tester,
    ) async {
      final store = InMemoryUserDataStore();
      final run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide', 'split_squat'], store: store);
      await run.startStep();
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await tapKey(tester, 'live-pause');
      await tapText(tester, 'Skip this exercise');
      expect(find.text('Exercise 2 of 2'), findsOneWidget);
      expect(_key('pause-sheet'), findsNothing);
      final stored = await _onlyRun(store);
      expect(stored.steps[0].outcome, StepOutcome(StepResult.skipped));
    });

    testWidgets('after a set: the step cannot be skipped; Next exercise '
        'keeps it partly done with its entry', (tester) async {
      final store = InMemoryUserDataStore();
      final run = CoachingRunDriver(tester);
      await run.openRoutine(
        ['wall_slide', 'split_squat'],
        store: store,
        sets: 2,
      );
      await run.startStep();
      await run.setUpAndPlay();
      await run.startNow();
      await tapKey(tester, 'live-pause');
      expect(find.text('Skip this exercise'), findsNothing);
      expect(find.text('Next exercise'), findsOneWidget);
      await tapText(tester, 'Next exercise');
      expect(find.text('Exercise 2 of 2'), findsOneWidget);
      final stored = await _onlyRun(store);
      expect(stored.steps[0].outcome?.result, StepResult.partlyDone);
      expect(stored.steps[0].entry?.sets, hasLength(1));
      expect(stored.steps[0].entry?.isFinished, isTrue);
    });
  });

  testWidgets('a single exercise is a one-step routine: no change-over, and '
      'its last set summary ends the run (RO-1)', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store);
    await run.start();
    expect(find.byType(ChangeOverView), findsNothing);
    expect(find.text('Set up'), findsOneWidget);
    await run.setUpAndPlay();
    expect(find.text('Done'), findsOneWidget);
    await run.leaveSummary();
    expect(find.byType(RoutineSummaryView), findsNothing);
    expect(locationOf(container), Routes.exercise('wall_slide'));
    final stored = await _onlyRun(store);
    expect(stored.status, RunStatus.finished);
    expect(stored.routineName, 'Wall slide');
    expect(stored.routineId, isNull);
    expect(stored.steps.single.outcome?.result, StepResult.done);
    // Stored as a single exercise: History lists it under Exercises only.
    expect(stored.single, isTrue);
  });

  testWidgets('a single exercise left with Back is stored as ended early', (
    tester,
  ) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openExercise(store: store);
    await run.start();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    final stored = await _onlyRun(store);
    expect(stored.status, RunStatus.endedEarly);
    // Ended while exercising, before a set was saved (R1).
    expect(stored.steps.single.outcome, StepOutcome(StepResult.partlyDone));
  });

  testWidgets('the app closed after a set is stored: the run, closed as '
      'unfinished on the next start, keeps the set (D51)', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat'], store: store);
    await run.startStep();
    await run.setUpAndPlay();
    // The set summary: the set is stored, the step not yet closed.
    expect(find.text('10 reps'), findsOneWidget);
    final entry = (await store.exerciseHistory.entries()).single;
    expect((await _onlyRun(store)).steps.first.outcome, isNull);

    // The app is swiped away; the next start closes the run.
    await store.routineRuns.closeUnfinished();

    final stored = await _onlyRun(store);
    expect(stored.status, RunStatus.unfinished);
    expect(
      stored.steps.first.outcome,
      StepOutcome(StepResult.partlyDone, entryId: entry.id),
    );
    expect(stored.steps.first.entry?.totalReps, 10);
    expect(stored.steps.last.outcome, StepOutcome(StepResult.notReached));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the split squat closed on its right-side prompt keeps its '
      'left side in the run (D29, D51)', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openExercise(exerciseId: 'split_squat', store: store);
    await run.start();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('other-side-prompt')), findsOneWidget);

    await store.routineRuns.closeUnfinished();

    final entry = (await store.exerciseHistory.entries()).single;
    final stored = await _onlyRun(store);
    expect(
      stored.steps.single.outcome,
      StepOutcome(StepResult.partlyDone, entryId: entry.id),
    );
    expect(stored.steps.single.entry?.sets.single.coachedSide, Side.left);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the run route without a run goes home', (tester) async {
    final container = await pumpApp(tester);
    routerOf(container).go(Routes.run);
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.home);
  });

  testWidgets('leaving the app mid-set and coming back before a frame is '
      'drawn does not restart the camera under the pause sheet', (
    tester,
  ) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat']);
    await run.startStep();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    expect(run.source.starts, 1);
    // No frame while hidden: the whole trip happens before the next pump.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(_key('pause-sheet'), findsOneWidget);
    expect(run.source.running, isFalse);
    expect(run.source.starts, 1);
  });

  for (final loadAfterResume in [false, true]) {
    final loadTiming = loadAfterResume ? 'after return' : 'in background';
    testWidgets('set loading $loadTiming keeps the camera off until setup', (
      tester,
    ) async {
      final table = (await loadHomeContent(testAssetReader())).exercises;
      final delayedTable = Completer<ExerciseTable>();
      var delayLoad = false;
      final run = CoachingRunDriver(tester);
      final container = await run.openRoutine(
        ['wall_slide'],
        sets: 2,
        overrides: [
          exerciseTableProvider.overrideWith((ref) async {
            return delayLoad ? delayedTable.future : table;
          }),
        ],
      );
      await run.startStep();
      await run.setUpAndPlay();

      delayLoad = true;
      container.invalidate(exerciseTableProvider);
      await tester.pump(RunCountdown.tapGuard);
      await tester.tap(_key('summary-done'));
      await tester.pump();
      expect(run.sources, hasLength(2));
      expect(run.source.starts, 0);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      if (!loadAfterResume) {
        delayedTable.complete(table);
        await tester.pump();
        expect(run.source.starts, 0);
      }

      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      if (loadAfterResume) delayedTable.complete(table);
      await tester.pumpAndSettle();
      expect(_key('pause-sheet'), findsOneWidget);
      expect(run.source.starts, 0);

      await tapText(tester, 'Resume');
      expect(run.source.starts, 0);
      await tapText(tester, "I'm set up");
      expect(run.source.starts, 1);
    });
  }

  testWidgets("Back on a step's last set summary while its rest runs "
      'pauses the run, rest and all (D58)', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat'], store: store);
    await run.startStep();
    await run.setUpAndPlay();
    expect(find.text('Next: Split squat, in 0:30'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_key('pause-sheet'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Next: Split squat, in 0:30'), findsOneWidget);
    await tapText(tester, 'Resume');
    await run.leaveSummary();
    expect(find.byType(ChangeOverView), findsOneWidget);
    final stored = await _onlyRun(store);
    expect(stored.steps.first.outcome?.result, StepResult.done);
  });

  testWidgets("Back on the last summary of a routine's last step moves on, "
      'as Done does', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide'], store: store);
    await run.startStep();
    await run.setUpAndPlay();
    expect(find.text('See summary'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(RoutineSummaryView), findsOneWidget);
  });

  testWidgets("a tap on the pause sheet's scrim does not leave the run", (
    tester,
  ) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openExercise(store: store);
    await run.start();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await tapKey(tester, 'live-pause');
    expect(_key('pause-sheet'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(_key('pause-sheet'), findsOneWidget);
    expect((await _onlyRun(store)).status, RunStatus.inProgress);
  });

  testWidgets('a single exercise keeps one run when the router rebuilds '
      'its page', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store);
    await run.start();
    routerOf(container).refresh();
    await tester.pumpAndSettle();
    final runs = await store.routineRuns.runs();
    expect(runs, hasLength(1));
    expect(runs.single.status, RunStatus.inProgress);
  });

  testWidgets('when every save of a step fails, the summary says so and the '
      'step is stored as skipped', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openRoutine(
      ['wall_slide', 'split_squat'],
      store: store,
      overrides: [
        exerciseHistoryRepositoryProvider.overrideWithValue(_FailingHistory()),
      ],
    );
    await run.startStep();
    await run.setUpAndPlay();
    await run.leaveSummary();
    await tapKey(tester, 'change-over-end');
    await _confirm(tester, 'End routine');
    expect(find.byType(RoutineSummaryView), findsOneWidget);
    expect(_key('routine-summary-save-failed'), findsOneWidget);
    final stored = await _onlyRun(store);
    expect(stored.steps.first.outcome?.result, StepResult.skipped);
  });

  group('large text (NF-8)', () {
    for (final scale in [2.0, 3.0]) {
      testWidgets('change-over and routine summary at text scale $scale on '
          'a small phone: nothing clipped, every control reachable', (
        tester,
      ) async {
        useScreen(tester, const Size(375, 667), textScale: scale);
        final run = CoachingRunDriver(tester);
        await run.openRoutine(['split_squat', 'wall_slide']);
        await tester.pump(ChangeOverView.tapGuard);
        await tester.scrollUntilVisible(
          find.text('Left side toward phone, left foot forward'),
          100,
        );
        await expectPageReadable(tester);
        for (final k in [
          'change-over-end',
          'change-over-skip',
          'change-over-start',
        ]) {
          await expectReachable(tester, _key(k));
        }
        // Back to the top, where End routine is.
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
        await tester.pumpAndSettle();
        await tapKey(tester, 'change-over-end');
        await _confirm(tester, 'End routine');
        expect(find.byType(RoutineSummaryView), findsOneWidget);
        await expectPageReadable(tester);
        await expectReachable(tester, _key('routine-summary-done'));
      });

      testWidgets('live Pause and the pause sheet at text scale $scale on a '
          'small phone: nothing clipped, every control reachable', (
        tester,
      ) async {
        useScreen(tester, const Size(375, 667), textScale: scale);
        final run = CoachingRunDriver(tester);
        await run.openRoutine(['wall_slide', 'split_squat']);
        await run.startStep();
        final setUp = find.text("I'm set up");
        await tester.ensureVisible(setUp);
        await tester.tap(setUp);
        await tester.pump();
        await expectReachable(tester, _key('live-pause'));
        await tapKey(tester, 'live-pause');
        expect(_key('pause-sheet'), findsOneWidget);
        await expectPageReadable(tester);
        for (final k in ['pause-skip', 'pause-end']) {
          await expectReachable(tester, _key(k));
        }
        await tapText(tester, 'Resume');
        expect(_key('pause-sheet'), findsNothing);
      });
    }
  });

  group('accessibility guidelines (NF-8)', () {
    testWidgets('change-over with the turn card', (tester) async {
      useScreen(tester, tallScreen);
      final run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide', 'split_squat']);
      await run.startStep();
      await run.setUpAndPlay();
      await run.leaveSummary();
      expect(_key('change-over-turn'), findsOneWidget);
      await expectMeetsGuidelines(tester);
    });

    testWidgets('pause sheet', (tester) async {
      useScreen(tester, tallScreen);
      final run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide', 'split_squat']);
      await run.startStep();
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await tapKey(tester, 'live-pause');
      await expectMeetsGuidelines(tester);
    });

    testWidgets('routine summary', (tester) async {
      useScreen(tester, tallScreen);
      final run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide', 'split_squat']);
      await run.startStep();
      await run.setUpAndPlay();
      await run.leaveSummary();
      await tapKey(tester, 'change-over-end');
      await _confirm(tester, 'End routine');
      expect(find.byType(RoutineSummaryView), findsOneWidget);
      await expectMeetsGuidelines(tester);
    });
  });
}
