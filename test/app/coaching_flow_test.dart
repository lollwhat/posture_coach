import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/widgets/rep_row.dart';
import 'package:posture_coach/features/coaching/run_countdown.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/coaching/set_comparison.dart';
import 'package:posture_coach/features/coaching/set_cue_reminder.dart';
import 'package:posture_coach/features/exercise/exercise_screen.dart';
import 'package:posture_coach/features/history/exercise_history_repository.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/routine_run_repository.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';

import '../support/coaching_run_driver.dart';
import '../support/test_content.dart';

/// A coaching run from the exercise screen (M9): its sets at the dose set
/// there (D52), as a one-step routine (R3, RO-1), the set summary with its
/// rep row (D44), the rest between sets, the pain note after the last set
/// (D30; no "How did that feel?" since D52), saving to History as one
/// entry (HE-1, D43(e)), and the way back to the exercise screen.
void main() {
  final reminder = find.byType(SetCueReminder);
  final comparison = find.byType(SetComparison);
  const elbowsCue = 'Keep your elbows level.';

  /// A store with one earlier rated wall slide run. A 2-set run sets 2 in
  /// the dose sheet (`openExercise(sets: 2)`, D52).
  Future<InMemoryUserDataStore> twoSetStore() async {
    final store = InMemoryUserDataStore();
    await storeRun(
      store,
      'wall_slide',
      at: DateTime(2026, 12, 1),
      rating: FeelRating.aboutRight,
    );
    return store;
  }

  /// The entries of [exerciseId] stored by this run (not [before]).
  Future<List<ExerciseEntry>> runEntries(
    UserDataStore store,
    String exerciseId, {
    int before = 0,
  }) async => [
    for (final e in await store.exerciseHistory.entries())
      if (e.exerciseId == exerciseId && e.id > before) e,
  ];

  testWidgets('a 1-set run saves one finished entry with one set, then Done '
      'returns to the exercise screen (M9, HE-1)', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store);
    await run.start();

    expect(find.byType(CoachingScreen), findsOneWidget);
    expect(locationOf(container), Routes.coach('wall_slide'));
    expect(find.text('Set up'), findsOneWidget);
    // Camera access is asked for when the camera is first needed (ON-4).
    expect(run.sources.every((s) => s.starts == 0), isTrue);

    await run.setUpAndPlay();
    // Ended by itself at the catalogue's 10 reps (the take has 11).
    expect(find.text('10 reps'), findsOneWidget);
    // One set: no "Set 1 of 1", no rest, and the last-set extras.
    expect(find.byKey(const Key('summary-set')), findsNothing);
    expect(find.text('Done'), findsOneWidget);
    // D52: no "How did that feel?".
    expect(find.byKey(const Key('feel-question')), findsNothing);
    expect(find.byKey(const Key('pain-note')), findsOneWidget);
    expect(find.text(painNoteText), findsOneWidget);

    // Stored when the set ended, not yet finished.
    var entries = await store.exerciseHistory.entries();
    expect(entries, hasLength(1));
    expect(entries.single.sets, hasLength(1));
    expect(entries.single.sets.single.reps.length, 10);
    expect(entries.single.finishedAt, isNull);

    await run.leaveSummary();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(find.byType(ExerciseScreen), findsOneWidget);
    expect(find.byType(CoachingScreen), findsNothing);
    entries = await store.exerciseHistory.entries();
    expect(entries.single.finishedAt, isNotNull);
    expect(entries.single.sets, hasLength(1));
    expect(entries.single.feelRating, isNull);
    // Leaving the screen disposed the camera source.
    expect(run.source.disposed, isTrue);
  });

  testWidgets('the Exercises tab shows the run just saved on the '
      'exercise\'s Last time line, and the next run replaces it (HO-1)', (
    tester,
  ) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('exercise_wall_slide')),
        matching: find.text('Not done yet'),
      ),
      findsOneWidget,
    );

    await tapKey(tester, 'exercise_wall_slide');
    await run.start();
    await run.setUpAndPlay();
    await run.leaveSummary();
    final entry = (await store.exerciseHistory.entries()).single;
    expect(entry.totalReps, 10);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercises);
    final line = find.descendant(
      of: find.byKey(const ValueKey('exercise_wall_slide')),
      matching: find.textContaining('Last time'),
    );
    // Counts as the run stored them; the take has cued reps (7 to 9).
    expect(
      tester.widget<Text>(line).data,
      contains('${entry.cleanReps} of 10 reps without a form cue'),
    );
    expect(entry.cleanReps, lessThan(10));
    expect(
      tester.widget<Text>(line).data,
      startsWith('Last time: ${entry.startedAt.day} '),
    );
  });

  testWidgets('the set summary shows one marker per rep, the cued reps '
      'marked and listed with their History labels, and the total line '
      '(D44)', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openExercise();
    await run.start();
    await run.setUpAndPlay();

    expect(find.byKey(const Key('rep-row')), findsOneWidget);
    final pills = tester
        .widgetList<RepMarkerPill>(find.byType(RepMarkerPill))
        .toList();
    expect(
      [for (final p in pills) p.marker.number],
      [for (var i = 1; i <= 10; i++) i],
    );
    expect(
      [
        for (final p in pills)
          if (p.marker.cued) p.marker.number,
      ],
      [7, 8, 9],
    );
    // Their shape is checked in test/app/widgets/rep_row_test.dart.
    expect(find.text('7 of 10 reps without a form cue'), findsOneWidget);
    expect(find.text('7, 8, 9: Elbows uneven'), findsOneWidget);
    // One text alternative for the whole row.
    expect(
      find.bySemanticsLabel('10 reps. Form cue on reps 7, 8 and 9.'),
      findsOneWidget,
    );
    // No grading words anywhere on it.
    for (final word in ['good', 'bad', 'correct', 'wrong']) {
      expect(find.textContaining(word, findRichText: true), findsNothing);
    }
  });

  testWidgets('a 2-set run: set summary → rest with the camera off → '
      'Start now → set 2 with the framing check, no setup step → final '
      'summary; one entry with two sets (M9)', (tester) async {
    final store = await twoSetStore();
    final before = (await store.exerciseHistory.entries()).single.id;
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store, sets: 2);
    await run.start();
    await run.setUpAndPlay();

    // Set 1's summary: no pain note yet.
    expect(find.text('Set 1 of 2'), findsOneWidget);
    expect(comparison, findsNothing);
    expect(find.byKey(const Key('feel-question')), findsNothing);
    expect(find.byKey(const Key('pain-note')), findsNothing);
    var entries = await runEntries(store, 'wall_slide', before: before);
    expect(entries.single.sets, hasLength(1));

    // D58: the rest runs on the summary as soon as it shows, with no tap.
    expect(find.text('Set 2 of 2 starts in 0:30'), findsOneWidget);
    expect(find.bySemanticsLabel('Set 2 of 2 starts in 0:30'), findsOneWidget);
    expect(find.text('Start now'), findsOneWidget);
    expect(run.speaker.said.last, endsWith('10. Done. Rest for 30 seconds.'));
    expect(reminder.hitTestable(), findsOneWidget);
    expect(find.text('Elbows level.'), findsOneWidget);
    expect(find.text(elbowsCue), findsNothing);
    expect(find.text('On 3 reps (7, 8 and 9)'), findsOneWidget);
    expect(find.text('7, 8, 9: Elbows uneven'), findsOneWidget);
    // Camera off during the rest (developer's decision, 6 Dec).
    expect(run.sources, hasLength(1));
    expect(run.sources.single.running, isFalse);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Set 2 of 2 starts in 0:25'), findsOneWidget);

    await run.startNow();
    expect(find.byKey(const Key('summary-rest')), findsNothing);
    expect(reminder, findsNothing);
    expect(run.sources.first.disposed, isTrue);
    // A new camera source, started without the setup step; the framing
    // check runs again.
    expect(find.text('Set up'), findsNothing);
    expect(run.sources, hasLength(2));
    expect(run.source.running, isTrue);
    expect(find.byKey(const Key('phase')), findsOneWidget);
    expect(find.text('Getting ready'), findsOneWidget);
    expect(locationOf(container), Routes.coach('wall_slide'));

    await run.play();
    expect(find.text('Set 2 of 2'), findsOneWidget);
    expect(comparison, findsOneWidget);
    expect(find.text('Set 1, 7 of 10 reps'), findsOneWidget);
    expect(find.text('Set 2, 7 of 10 reps'), findsOneWidget);
    expect(find.text('Set 1, cue on 3 of 10 reps'), findsOneWidget);
    expect(find.text('Set 2, cue on 3 of 10 reps'), findsOneWidget);
    expect(find.text('10 reps'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(run.speaker.said.last, endsWith('10. Done.'));
    expect(find.byKey(const Key('pain-note')), findsOneWidget);
    expect(reminder, findsNothing);
    expect(find.text(elbowsCue), findsOneWidget);
    entries = await runEntries(store, 'wall_slide', before: before);
    expect(entries.single.sets, hasLength(2));
    expect(entries.single.finishedAt, isNull);

    await run.leaveSummary();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    entries = await runEntries(store, 'wall_slide', before: before);
    expect(entries, hasLength(1));
    expect(entries.single.sets, hasLength(2));
    expect(entries.single.finishedAt, isNotNull);
  });

  testWidgets('the rest on the summary ends by itself after 30 s and set 2 '
      'starts (D58)', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openExercise(store: await twoSetStore(), sets: 2);
    await run.start();
    await run.setUpAndPlay();
    for (var s = 0; s < 29; s++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Set 2 of 2 starts in 0:01'), findsOneWidget);
    expect(reminder.hitTestable(), findsOneWidget);
    expect(run.sources, hasLength(1));
    await tester.pump(const Duration(seconds: 1));
    await run.settleLoad();
    expect(find.byKey(const Key('summary-rest')), findsNothing);
    expect(run.sources, hasLength(2));
    expect(run.source.running, isTrue);
  });

  testWidgets('a no-rest summary shows the cue even when saving fails, '
      'and Start set 2 goes straight to coaching', (tester) async {
    final history = _FailingHistory()..failStart = true;
    final run = CoachingRunDriver(tester);
    await run.openExercise(
      sets: 2,
      overrides: [exerciseHistoryRepositoryProvider.overrideWithValue(history)],
    );
    await tapKey(tester, 'dose_change');
    final lessRest = find.descendant(
      of: find.byKey(const Key('dose_rest')),
      matching: find.byKey(const Key('stepper-decrease')),
    );
    for (var i = 0; i < 2; i++) {
      await tester.tap(lessRest);
      await tester.pump();
    }
    await tapText(tester, 'Done');
    await run.start();
    await run.setUpAndPlay();

    expect(find.byKey(const Key('summary-rest')), findsNothing);
    expect(find.byKey(const Key('summary-save-failed')), findsOneWidget);
    expect(reminder.hitTestable(), findsOneWidget);
    expect(find.text('Elbows level.'), findsOneWidget);
    expect(find.text(elbowsCue), findsNothing);
    expect(find.text('Start set 2').hitTestable(), findsOneWidget);
    await run.startNow();
    expect(reminder, findsNothing);
    expect(run.sources, hasLength(2));
    expect(run.source.running, isTrue);
    await run.play();
    expect(find.byKey(const Key('summary-save-failed')), findsOneWidget);
    await tester.scrollUntilVisible(comparison, 150);
    expect(find.text('Set 1, 7 of 10 reps'), findsOneWidget);
    expect(find.text('Set 2, 7 of 10 reps'), findsOneWidget);
  });

  testWidgets('a routine rest for a different exercise keeps the safety '
      'note and regular cue details', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat']);
    await run.startStep();
    await run.setUpAndPlay();

    expect(find.textContaining('Next: Split squat, in'), findsOneWidget);
    expect(find.byKey(const Key('pain-note')), findsOneWidget);
    expect(find.text(elbowsCue), findsOneWidget);
    expect(reminder, findsNothing);
    await run.startNow();
    expect(find.byKey(const Key('change-over-start')), findsOneWidget);
    expect(reminder, findsNothing);
    expect(find.text(elbowsCue), findsNothing);
  });

  testWidgets('routine comparisons use only the previous set and reset '
      'at the next step of the same exercise', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'wall_slide'], sets: 3);
    await run.startStep();
    await run.setUpAndPlay();
    expect(comparison, findsNothing);
    await run.startNow();

    // End set 2 after five tracked reps, before the take's first cue.
    final count = find.byKey(const Key('count'));
    for (final frame in wallSlideLiveTake) {
      run.source.emit(frame.timestamp, frame);
      await tester.pump();
      if (tester.widget<Text>(count).data == '5') break;
    }
    expect(tester.widget<Text>(count).data, '5');
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('Set 1, 7 of 10 reps'), findsOneWidget);
    expect(find.text('Set 2, 5 of 5 reps'), findsOneWidget);
    expect(find.text('Set 1, cue on 3 of 10 reps'), findsOneWidget);
    expect(find.text('Set 2, cue on 0 of 5 reps'), findsOneWidget);
    expect(find.text('Set 3 of 3 starts in 0:30'), findsOneWidget);

    await run.startNow();
    await run.play();
    expect(find.byKey(const Key('pain-note')), findsOneWidget);
    await tester.scrollUntilVisible(comparison, 150);
    expect(find.text('Set 1, 7 of 10 reps'), findsNothing);
    expect(find.text('Set 2, 5 of 5 reps'), findsOneWidget);
    expect(find.text('Set 3, 7 of 10 reps'), findsOneWidget);
    expect(find.textContaining('cue on'), findsNothing);

    await run.startNow();
    await run.startStep();
    await run.setUpAndPlay();
    expect(find.text('Set 1 of 3'), findsOneWidget);
    expect(comparison, findsNothing);
  });

  testWidgets('the last set summary asks no "How did that feel?" and the '
      'entry has no rating; the exercise screen shows no set offer (D52 '
      'dropped D30\'s question and offer)', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    await run.openExercise(store: store);
    await run.start();
    await run.setUpAndPlay();

    expect(find.byKey(const Key('feel-question')), findsNothing);
    expect(find.text('How did that feel?'), findsNothing);
    expect(find.text('Too hard'), findsNothing);
    await run.leaveSummary();
    expect(find.byType(ExerciseScreen), findsOneWidget);
    final entry = (await store.exerciseHistory.entries()).single;
    expect(entry.feelRating, isNull);
    expect(entry.finishedAt, isNotNull);
    expect(find.text('Do 2 sets'), findsNothing);
    expect(find.byKey(const ValueKey('set_offer')), findsNothing);
  });

  testWidgets('split squat: the left side is stored when it ends; Done on '
      'the right side and Skip are each stored with it (D29; Skip stored '
      'since M10)', (tester) async {
    for (final (key, done) in [
      ('other-side-done', true),
      ('other-side-skip', false),
    ]) {
      final store = InMemoryUserDataStore();
      final run = CoachingRunDriver(tester);
      final container = await run.openExercise(
        exerciseId: 'split_squat',
        store: store,
      );
      await run.start();
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('other-side-prompt')), findsOneWidget);
      // The coached side is stored before the prompt is answered.
      var set = (await store.exerciseHistory.entries()).single.sets.single;
      expect(set.coachedSide, Side.left, reason: key);
      expect(set.selfReported, isNull, reason: key);

      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      set = (await store.exerciseHistory.entries()).single.sets.single;
      expect(
        set.selfReported,
        SelfReportedSide(side: Side.right, done: done),
        reason: key,
      );
      expect(find.byKey(const Key('summary-other-side')), findsOneWidget);

      await run.leaveSummary();
      expect(
        locationOf(container),
        Routes.exercise('split_squat'),
        reason: key,
      );
      expect(
        (await store.exerciseHistory.entries()).single.finishedAt,
        isNotNull,
        reason: key,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a failed save keeps the summary on screen and says so; '
      'leaving says the run was not saved', (tester) async {
    final history = _FailingHistory()..failStart = true;
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(
      overrides: [exerciseHistoryRepositoryProvider.overrideWithValue(history)],
    );
    await run.start();
    await run.setUpAndPlay();

    expect(find.text('10 reps'), findsOneWidget);
    expect(find.byKey(const Key('rep-row')), findsOneWidget);
    expect(find.byKey(const Key('summary-save-failed')), findsOneWidget);
    expect(history.calls, ['startEntry']);

    await run.leaveSummary();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(
      find.text("Part of this run couldn't be saved to History."),
      findsOneWidget,
    );
  });

  testWidgets('a failed second set keeps set 2 on screen, and the entry '
      'keeps set 1', (tester) async {
    final store = await twoSetStore();
    final history = _FailingHistory(store.exerciseHistory)..failAddSet = true;
    final before = (await store.exerciseHistory.entries()).single.id;
    final run = CoachingRunDriver(tester);
    await run.openExercise(
      sets: 2,
      store: store,
      overrides: [exerciseHistoryRepositoryProvider.overrideWithValue(history)],
    );
    await run.start();
    await run.setUpAndPlay();
    expect(find.byKey(const Key('summary-save-failed')), findsNothing);
    await run.startNow();
    await run.play();
    expect(find.text('Set 2 of 2'), findsOneWidget);
    expect(find.byKey(const Key('summary-save-failed')), findsOneWidget);
    final entries = await runEntries(store, 'wall_slide', before: before);
    expect(entries.single.sets, hasLength(1));
  });

  testWidgets('Start now on the summary takes no taps just after it opens, '
      'so a quick second tap on Finish does not skip the rest (D58)', (
    tester,
  ) async {
    final run = CoachingRunDriver(tester);
    await run.openExercise(store: await twoSetStore(), sets: 2);
    await run.start();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    // Finish ends the set by hand; Start now takes its place.
    await tester.tap(find.text('Stop'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final startNow = find.byKey(const Key('summary-done'));
    expect(find.byKey(const Key('summary-rest')), findsOneWidget);
    await tester.tap(startNow, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-rest')), findsOneWidget);
    expect(run.sources, hasLength(1));
  });

  testWidgets('a double tap on Start now starts set 2 once', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openExercise(store: await twoSetStore(), sets: 2);
    await run.start();
    await run.setUpAndPlay();
    await tester.pump(RunCountdown.tapGuard);
    final startNow = find.byKey(const Key('summary-done'));
    await tester.ensureVisible(startNow);
    await tester.tap(startNow);
    await tester.tap(startNow, warnIfMissed: false);
    await run.settleLoad();
    expect(find.byKey(const Key('summary-rest')), findsNothing);
    expect(run.sources, hasLength(2));
    expect(find.text('Getting ready'), findsOneWidget);
  });

  testWidgets('a double tap on the final Done finishes the entry once', (
    tester,
  ) async {
    final history = _FailingHistory();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(
      overrides: [exerciseHistoryRepositoryProvider.overrideWithValue(history)],
    );
    await run.start();
    await run.setUpAndPlay();
    final done = find.byKey(const Key('summary-done'));
    await tester.ensureVisible(done);
    await tester.pumpAndSettle();
    await tester.tap(done);
    await tester.tap(done, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(history.calls.where((c) => c == 'finishEntry'), hasLength(1));
  });

  testWidgets('a 2-set split squat: the right side of set 2 is stored with '
      'set 2 (D29)', (tester) async {
    final store = InMemoryUserDataStore();
    final first = await storeRun(
      store,
      'split_squat',
      at: DateTime(2026, 12, 1),
      rating: FeelRating.aboutRight,
    );
    final run = CoachingRunDriver(tester);
    await run.openExercise(exerciseId: 'split_squat', store: store, sets: 2);
    await run.start();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('other-side-skip')));
    await tester.pumpAndSettle();
    await run.startNow();
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('other-side-done')));
    await tester.pumpAndSettle();
    expect(find.text('Set 2 of 2'), findsOneWidget);
    final entry = (await runEntries(
      store,
      'split_squat',
      before: first,
    )).single;
    expect(entry.sets, hasLength(2));
    expect(entry.sets[0].coachedSide, Side.left);
    // Skip is stored since M10 (developer's decision).
    expect(
      entry.sets[0].selfReported,
      const SelfReportedSide(side: Side.right, done: false),
    );
    expect(entry.sets[1].coachedSide, Side.left);
    expect(
      entry.sets[1].selfReported,
      const SelfReportedSide(side: Side.right, done: true),
    );
  });

  testWidgets('a failed first write leaves later sets and their sides in '
      'routine History with a warning', (tester) async {
    final store = InMemoryUserDataStore();
    final firstWrite = Completer<void>();
    final history = _FailingHistory(store.exerciseHistory)
      ..beforeStart = firstWrite.future;
    final run = CoachingRunDriver(tester);
    var now = DateTime(2026, 12, 1, 10);
    await run.openRoutine(
      ['split_squat'],
      sets: 3,
      store: store,
      overrides: [
        exerciseHistoryRepositoryProvider.overrideWithValue(history),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    await run.startStep();
    await run.setUpAndPlay(take: splitSquatLiveTake);
    await tapKey(tester, 'other-side-done');

    // Queue the second set behind the first write and its side report.
    final second = now = now.add(const Duration(minutes: 1));
    await run.startNow();
    await run.play(take: splitSquatLiveTake);
    await tapKey(tester, 'other-side-done');
    expect(history.calls, ['startEntry']);
    history.beforeStart = null;
    firstWrite.completeError(Exception('disk full'));
    await tester.pumpAndSettle();
    expect(history.calls, ['startEntry', 'startEntry', 'addOtherSide']);
    expect(find.byKey(const Key('summary-save-failed')), findsOneWidget);

    final third = now = now.add(const Duration(minutes: 1));
    await run.startNow();
    await run.play(take: splitSquatLiveTake);
    await tapKey(tester, 'other-side-done');
    expect(find.byKey(const Key('summary-save-failed')), findsOneWidget);
    await run.leaveSummary();
    expect(
      find.byKey(const Key('routine-summary-save-failed')),
      findsOneWidget,
    );
    expect(history.calls, [
      'startEntry',
      'startEntry',
      'addOtherSide',
      'addSet',
      'addOtherSide',
      'finishEntry',
    ]);
    final entry = (await store.exerciseHistory.entries()).single;
    expect(entry.finishedAt, isNotNull);
    expect(entry.sets.map((s) => s.finishedAt), [second, third]);
    final step = (await store.routineRuns.runs()).single.steps.single;
    expect(step.outcome?.entryId, entry.id);
    expect(step.outcome?.result, StepResult.partlyDone);
    expect(step.entry?.id, entry.id);
    for (final set in step.entry!.sets) {
      expect(set.reps, hasLength(step.step.dose.reps!));
      expect(set.coachedSide, Side.left);
      expect(
        set.selfReported,
        const SelfReportedSide(side: Side.right, done: true),
      );
    }
  });

  testWidgets('when both starts fail, a 2-set run stores nothing and still '
      'leaves', (tester) async {
    final store = InMemoryUserDataStore();
    final history = _FailingHistory(store.exerciseHistory)..failStart = true;
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(
      sets: 2,
      store: store,
      overrides: [exerciseHistoryRepositoryProvider.overrideWithValue(history)],
    );
    await run.start();
    await run.setUpAndPlay();
    expect(find.byKey(const Key('summary-save-failed')), findsOneWidget);
    await run.startNow();
    await run.play();
    await run.leaveSummary();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(history.calls, ['startEntry', 'startEntry']);
    expect(await store.exerciseHistory.entries(), isEmpty);
    expect(
      find.text("Part of this run couldn't be saved to History."),
      findsOneWidget,
    );
  });

  testWidgets('a split squat comparison counts only the tracked side after '
      'Done and Skip on the self-reported side', (tester) async {
    final run = CoachingRunDriver(tester);
    final store = InMemoryUserDataStore();
    await run.openExercise(exerciseId: 'split_squat', sets: 2, store: store);
    await run.start();
    await run.setUpAndPlay(take: splitSquatLiveTake);
    await tapKey(tester, 'other-side-done');
    await run.startNow();
    await run.play(take: splitSquatLiveTake);
    await tapKey(tester, 'other-side-skip');

    final sets = (await store.exerciseHistory.entries()).single.sets;
    final card = tester.widget<SetComparison>(comparison);
    final left = card.comparisons.single;
    expect(left.side, Side.left);
    expect(find.text('Tracked left side'), findsOneWidget);
    expect(find.text('Tracked right side'), findsNothing);
    expect(left.previous.total, sets.first.reps.length);
    expect(left.current.total, sets.last.reps.length);
    expect(left.current.total, greaterThan(0));
  });

  testWidgets('an unexpected error while saving is reported, and the user '
      'can still leave; later saves still run', (tester) async {
    final history = _FailingHistory()..addSetThrowsError = true;
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(
      sets: 2,
      overrides: [exerciseHistoryRepositoryProvider.overrideWithValue(history)],
    );
    await run.start();
    await run.setUpAndPlay();
    await run.startNow();
    await run.play();
    expect(tester.takeException(), isA<StateError>());
    await tester.scrollUntilVisible(
      find.byKey(const Key('summary-save-failed')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('summary-save-failed')), findsOneWidget);
    await run.leaveSummary();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(history.calls, ['startEntry', 'addSet', 'finishEntry']);
  });

  testWidgets('History is read again after a run left during the rest', (
    tester,
  ) async {
    final store = await twoSetStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store, sets: 2);
    expect(await container.read(exerciseEntriesProvider.future), hasLength(1));
    await run.start();
    await run.setUpAndPlay();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(await container.read(exerciseEntriesProvider.future), hasLength(2));
  });

  testWidgets('a wall slide stopped before its first rep says so and saves '
      'nothing (developer\'s decision, 10 Dec)', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store);
    await run.start();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();

    expect(find.text('Stopped before the first rep'), findsOneWidget);
    expect(find.text(emptySetNote), findsOneWidget);
    expect(find.text('0 reps'), findsNothing);
    // The stop note stays (D30).
    expect(find.text(painNoteText), findsOneWidget);
    expect(await store.exerciseHistory.entries(), isEmpty);

    await run.leaveSummary();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(await store.exerciseHistory.entries(), isEmpty);
  });

  testWidgets('a 2-set wall slide: set 1 stopped before its first rep is not '
      'saved; set 2 starts the entry on its own', (tester) async {
    final store = await twoSetStore();
    final before = (await store.exerciseHistory.entries()).single.id;
    final run = CoachingRunDriver(tester);
    await run.openExercise(store: store, sets: 2);
    await run.start();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('Set 1 of 2'), findsOneWidget);
    expect(find.text('Stopped before the first rep'), findsOneWidget);
    expect(await runEntries(store, 'wall_slide', before: before), isEmpty);
    expect(reminder, findsNothing);

    // The rest runs on the summary (D58): Start now ends it.
    await run.startNow();
    await run.play();
    expect(find.text('10 reps'), findsOneWidget);
    expect(comparison, findsNothing);
    final entry = (await runEntries(
      store,
      'wall_slide',
      before: before,
    )).single;
    expect(entry.sets, hasLength(1));
    expect(entry.sets.single.reps, hasLength(10));
  });

  testWidgets('a run left during its first set leaves no entry (M6)', (
    tester,
  ) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store);
    await run.start();
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(await store.exerciseHistory.entries(), isEmpty);
  });

  testWidgets('a run left during the rest keeps set 1 in an unfinished '
      'entry', (tester) async {
    final store = await twoSetStore();
    final before = (await store.exerciseHistory.entries()).single.id;
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store, sets: 2);
    await run.start();
    await run.setUpAndPlay();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    final entries = await runEntries(store, 'wall_slide', before: before);
    expect(entries.single.sets, hasLength(1));
    expect(entries.single.finishedAt, isNull);
  });

  testWidgets('the first Start shows the camera-privacy explanation before '
      'the setup step and the camera request; later Starts do not (ON-3, '
      'ON-4, D28)', (tester) async {
    final run = CoachingRunDriver(tester);
    await run.openExercise(
      onboarding: const OnboardingRecord(disclaimerAccepted: true),
    );
    await run.start();
    expect(find.text('Your camera stays private'), findsOneWidget);
    expect(find.text('Set up'), findsNothing);
    expect(run.sources.every((s) => s.starts == 0), isTrue);
    await tapText(tester, 'Continue');
    expect(find.text('Set up'), findsOneWidget);
    expect(run.sources.every((s) => s.starts == 0), isTrue);

    // Leave before the camera starts, then start again.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseScreen), findsOneWidget);
    await run.start();
    expect(find.text('Your camera stays private'), findsNothing);
    expect(find.text('Set up'), findsOneWidget);
  });

  testWidgets('Android Back on the final summary finishes the run and '
      'returns to the exercise screen', (tester) async {
    final store = InMemoryUserDataStore();
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store);
    await run.start();
    await run.setUpAndPlay();
    expect(find.byKey(const Key('summary-count')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(
      (await store.exerciseHistory.entries()).single.finishedAt,
      isNotNull,
    );
  });

  testWidgets('Android Back on a set summary with its rest running leaves '
      'the exercise and keeps set 1, as Back during the rest did (D58)', (
    tester,
  ) async {
    final store = await twoSetStore();
    final before = (await store.exerciseHistory.entries()).single.id;
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(store: store, sets: 2);
    await run.start();
    await run.setUpAndPlay();
    expect(find.byKey(const Key('summary-rest')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    final entries = await runEntries(store, 'wall_slide', before: before);
    expect(entries.single.sets, hasLength(1));
  });

  testWidgets('Back during rest preserves a set whose save is still pending', (
    tester,
  ) async {
    final store = InMemoryUserDataStore();
    final releaseSave = Completer<void>();
    final history = _FailingHistory(store.exerciseHistory)
      ..beforeStart = releaseSave.future;
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(
      store: store,
      sets: 2,
      overrides: [exerciseHistoryRepositoryProvider.overrideWithValue(history)],
    );
    expect(await container.read(exerciseEntriesProvider.future), isEmpty);
    await run.start();
    await run.setUpAndPlay();
    expect(history.calls, ['startEntry']);
    expect(find.byKey(const Key('summary-rest')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
    releaseSave.complete();
    await tester.pumpAndSettle();

    final stored = (await store.routineRuns.runs()).single;
    expect(stored.status, RunStatus.endedEarly);
    expect(stored.steps.single.outcome?.result, StepResult.partlyDone);
    expect(stored.steps.single.entry?.totalReps, 10);
    expect(
      (await container.read(exerciseEntriesProvider.future)).single.finishedAt,
      isNull,
    );
  });

  testWidgets('a quick double tap on Start opens coaching once', (
    tester,
  ) async {
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise();
    final startButton = find.byKey(const ValueKey('start_exercise'));
    await tester.tap(startButton);
    await tester.tap(startButton, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      routerOf(container).routerDelegate.currentConfiguration.matches
          .where((m) => m.matchedLocation == Routes.coach('wall_slide'))
          .length,
      1,
    );
  });

  testWidgets('leaving from the setup step returns to the exercise screen', (
    tester,
  ) async {
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise();
    await run.start();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
  });
}

/// [InMemoryExerciseHistory] (or another store's history) whose writes can
/// be made to fail.
class _FailingHistory implements ExerciseHistoryRepository {
  _FailingHistory([ExerciseHistoryRepository? inner])
    : _inner = inner ?? InMemoryExerciseHistory();

  final ExerciseHistoryRepository _inner;
  Future<void>? beforeStart;
  bool failStart = false;
  bool failAddSet = false;

  /// [addSet] throws an [Error] (a bug), not an [Exception].
  bool addSetThrowsError = false;

  /// Write calls made, in order.
  final calls = <String>[];

  @override
  Future<int> startEntry(CompletedSet firstSet) async {
    calls.add('startEntry');
    if (beforeStart case final gate?) await gate;
    if (failStart) throw Exception('disk full');
    return _inner.startEntry(firstSet);
  }

  @override
  Future<void> addSet(int entryId, CompletedSet set) async {
    calls.add('addSet');
    if (failAddSet) throw Exception('disk full');
    if (addSetThrowsError) throw StateError('bug');
    return _inner.addSet(entryId, set);
  }

  @override
  Future<void> addOtherSide(int entryId, SelfReportedSide other) {
    calls.add('addOtherSide');
    return _inner.addOtherSide(entryId, other);
  }

  @override
  Future<void> addSecondSide(int entryId, CompletedSet second) {
    calls.add('addSecondSide');
    return _inner.addSecondSide(entryId, second);
  }

  @override
  Future<void> finishEntry(int entryId, DateTime at) {
    calls.add('finishEntry');
    return _inner.finishEntry(entryId, at);
  }

  @override
  Future<void> rateEntry(int entryId, FeelRating rating) {
    calls.add('rateEntry');
    return _inner.rateEntry(entryId, rating);
  }

  @override
  Future<List<ExerciseEntry>> entries() => _inner.entries();

  @override
  Future<ExerciseEntry?> latestFinishedEntry(String exerciseId) =>
      _inner.latestFinishedEntry(exerciseId);
}
