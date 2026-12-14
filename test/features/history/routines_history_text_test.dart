import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/history_text.dart';
import 'package:posture_coach/features/history/routine_run_repository.dart';
import 'package:posture_coach/features/history/routines_history.dart';

/// The words of History's Routines view (R5): counts only (NF-6).
void main() {
  final at = DateTime(2026, 12, 8, 7);

  CompletedSet set({
    bool hold = false,
    int heldSeconds = 0,
    int reps = 2,
    int cued = 0,
    Side? side,
  }) => CompletedSet(
    exerciseId: 'x',
    exerciseName: 'X',
    startedAt: at,
    finishedAt: at,
    isHold: hold,
    held: Duration(seconds: heldSeconds),
    coachedSide: side,
    reps: [
      for (var i = 0; i < (hold ? 0 : reps); i++)
        RepResult(
          number: i + 1,
          completedAt: Duration(seconds: i),
          flaggedRules: i < cued ? const ['r'] : const [],
        ),
    ],
  );

  ExerciseEntry entry(List<CompletedSet> sets) => ExerciseEntry(
    id: 1,
    exerciseId: 'x',
    exerciseName: 'X',
    startedAt: at,
    sets: sets,
  );

  final reps = Dose(sets: 2, reps: 10, restSeconds: 30);
  final hold = Dose(sets: 1, holdSeconds: 20, restSeconds: 30);

  StepSummary step(StepResult r, {Dose? dose, ExerciseEntry? e}) => StepSummary(
    step: RoutineStep(exerciseId: 'x', dose: dose ?? reps),
    result: r,
    entry: e,
  );

  group('historyStepLineText', () {
    test('every outcome', () {
      String line(StepSummary s) => historyStepLineText(s, perSide: false);
      expect(line(step(StepResult.skipped)), 'Skipped');
      expect(line(step(StepResult.notReached)), 'Not reached');
      expect(line(step(StepResult.partlyDone)), 'Ended before a set was saved');
      expect(
        line(step(StepResult.done, e: entry([set(cued: 1), set(reps: 3)]))),
        '2 × 10 · 4 of 5 reps without a form cue',
      );
      expect(
        line(step(StepResult.partlyDone, e: entry([set()]))),
        '1 of 2 sets · 2 of 2 reps without a form cue',
      );
      expect(
        line(step(StepResult.partlyDone, e: entry([set(reps: 0)]))),
        '1 of 2 sets · no reps counted',
      );
    });

    test('a hold gives the time held, and no reps', () {
      expect(
        historyStepLineText(
          step(
            StepResult.done,
            dose: hold,
            e: entry([set(hold: true, heldSeconds: 21)]),
          ),
          perSide: false,
        ),
        '1 × 20 s hold · held 0:21',
      );
    });

    test('a per-side exercise names the side the camera tracked (D29), '
        'and names none when its sets tracked different sides', () {
      final left = entry([set(side: Side.left), set(side: Side.left)]);
      expect(
        historyStepLineText(step(StepResult.done, e: left), perSide: true),
        '2 × 10 each side · left 4 of 4 reps without a form cue',
      );
      final both = entry([set(side: Side.left), set(side: Side.right)]);
      expect(
        historyStepLineText(step(StepResult.done, e: both), perSide: true),
        '2 × 10 each side · 4 of 4 reps without a form cue',
      );
    });
  });

  test('a step coached on both sides (R6) counts both and says so', () {
    CompletedSet twoSided(int left, int right, {int cued = 0}) => set(
      reps: left,
      side: Side.left,
    ).withSecondSide(set(reps: right, cued: cued, side: Side.right));
    final e = entry([twoSided(10, 10, cued: 1), twoSided(10, 8)]);
    expect(
      historyStepLineText(step(StepResult.done, e: e), perSide: true),
      '2 × 10 each side · 37 of 38 reps without a form cue, '
      'left and right sides',
    );
  });

  test('a two-sided hold says its time is of both sides (R6)', () {
    final e = entry([
      set(
        hold: true,
        heldSeconds: 20,
        side: Side.left,
      ).withSecondSide(set(hold: true, heldSeconds: 21, side: Side.right)),
    ]);
    expect(
      historyStepLineText(
        step(StepResult.done, dose: hold, e: e),
        perSide: true,
      ),
      '1 × 20 s hold each side · held 0:41, left and right sides',
    );
  });

  test('a step with the right side on some sets only names no side (R6)', () {
    final e = entry([
      set(side: Side.left).withSecondSide(set(side: Side.right)),
      set(side: Side.left),
    ]);
    expect(
      historyStepLineText(step(StepResult.partlyDone, e: e), perSide: true),
      '2 × 10 each side · 6 of 6 reps without a form cue',
    );
  });

  group('runLineText', () {
    StoredRun run(RunStatus status, List<StepSummary> steps) => StoredRun(
      id: 1,
      routineName: 'R',
      startedAt: at,
      status: status,
      steps: [
        for (final s in steps)
          StoredRunStep(
            step: s.step,
            outcome: StepOutcome(s.result, entryId: s.entry?.id),
            entry: s.entry,
          ),
      ],
    );
    String line(RunStatus status, List<StepSummary> steps) =>
        runLineText(run(status, steps), steps);

    final done = step(StepResult.done, e: entry([set(), set()]));

    test('a routine: steps with sets out of all, skipped ones, and how it '
        'ended', () {
      final steps = [done, step(StepResult.skipped), done];
      expect(
        line(RunStatus.finished, steps),
        'Tue 8 Dec · 2 of 3 exercises with saved sets, 1 '
        'skipped',
      );
      final early = [
        step(StepResult.partlyDone, e: entry([set()])),
        step(StepResult.notReached),
      ];
      expect(
        line(RunStatus.endedEarly, early),
        'Tue 8 Dec · ended early, 1 of 2 exercises with saved sets',
      );
      final closed = [
        done,
        step(StepResult.partlyDone),
        step(StepResult.notReached),
      ];
      expect(
        line(RunStatus.unfinished, closed),
        'Tue 8 Dec · unfinished, 1 of 3 exercises with saved sets',
      );
    });

    test('a one-step routine: its reps, its hold, or what stopped it', () {
      expect(
        line(RunStatus.finished, [done]),
        'Tue 8 Dec · 4 of 4 reps without a form cue',
      );
      expect(
        line(RunStatus.finished, [
          step(
            StepResult.done,
            dose: hold,
            e: entry([set(hold: true, heldSeconds: 40)]),
          ),
        ]),
        'Tue 8 Dec · held 0:40',
      );
      expect(
        line(RunStatus.finished, [step(StepResult.skipped)]),
        'Tue 8 Dec · skipped',
      );
      expect(
        line(RunStatus.endedEarly, [step(StepResult.notReached)]),
        'Tue 8 Dec · ended early, not started',
      );
      expect(
        line(RunStatus.unfinished, [step(StepResult.partlyDone)]),
        'Tue 8 Dec · unfinished, ended before a set was saved',
      );
    });
  });

  group('weekHeadingText', () {
    final now = DateTime(2026, 12, 9);
    String heading(
      DateTime monday, {
      bool thisWeek = false,
      bool last = false,
    }) => weekHeadingText(
      thisWeek: thisWeek,
      lastWeek: last,
      monday: monday,
      sunday: DateTime(monday.year, monday.month, monday.day + 6),
      now: now,
    );

    test('this week, last week, a range, across a month, another year', () {
      expect(heading(DateTime(2026, 12, 7), thisWeek: true), 'This week');
      expect(heading(DateTime(2026, 11, 30), last: true), 'Last week');
      expect(heading(DateTime(2026, 11, 16)), '16 – 22 Nov');
      expect(heading(DateTime(2026, 10, 26)), '26 Oct – 1 Nov');
      expect(heading(DateTime(2025, 12, 22)), '22 – 28 Dec 2025');
      // A week that ends in the new year counts as that year.
      expect(heading(DateTime(2025, 12, 29)), '29 Dec – 4 Jan');
    });
  });

  test('spokenLine reads a comma for each dot (R4 note)', () {
    expect(
      spokenLine('Tue 8 Dec · 3 of 4 exercises with saved sets'),
      'Tue 8 Dec, 3 of 4 exercises with saved sets',
    );
  });

  test('dayText and clockText', () {
    expect(dayText(DateTime(2026, 12, 7, 23, 59)), 'Mon 7 Dec');
    expect(clockText(const Duration(seconds: 75)), '1:15');
  });
}
