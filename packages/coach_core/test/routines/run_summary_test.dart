import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

final _t = DateTime(2026, 12, 10, 9);

CompletedSet _set(String exerciseId, List<List<String>> repFlags) =>
    CompletedSet(
      exerciseId: exerciseId,
      exerciseName: exerciseId,
      startedAt: _t,
      finishedAt: _t,
      isHold: false,
      held: Duration.zero,
      reps: [
        for (final (i, f) in repFlags.indexed)
          RepResult(
            number: i + 1,
            completedAt: Duration(seconds: i),
            flaggedRules: f,
          ),
      ],
    );

ExerciseEntry _entry(int id, String exerciseId, List<CompletedSet> sets) =>
    ExerciseEntry(
      id: id,
      exerciseId: exerciseId,
      exerciseName: exerciseId,
      startedAt: _t,
      sets: sets,
    );

RoutineStep _step(String id) =>
    RoutineStep(exerciseId: id, dose: Dose(sets: 2, reps: 3, restSeconds: 30));

/// The routine summary (R3): counts only (NF-6).
void main() {
  final routine = Routine(
    name: 'Morning',
    steps: [
      _step('wall_slide'),
      _step('split_squat'),
      _step('wall_slide'),
      _step('split_squat'),
    ],
  );
  final wall = _entry(1, 'wall_slide', [
    _set('wall_slide', [
      [],
      ['elbows'],
      [],
    ]),
    _set('wall_slide', [
      ['elbows'],
      [],
      ['elbows', 'depth'],
    ]),
  ]);
  final squat = _entry(2, 'split_squat', [
    _set('split_squat', [
      ['trunk'],
      [],
      [],
    ]),
  ]);

  test('counts exercises with sets, sets and reps; skipped and not reached '
      'steps add nothing', () {
    final s = RoutineRunSummary.of(
      routine,
      [
        StepOutcome(StepResult.done, entryId: 1),
        StepOutcome(StepResult.partlyDone, entryId: 2),
        StepOutcome(StepResult.skipped),
        StepOutcome(StepResult.notReached),
      ],
      entries: {1: wall, 2: squat},
    );
    expect(s.totalExercises, 4);
    expect(s.exercisesWithSets, 2);
    expect(s.sets, 3);
    expect(s.reps, 9);
    expect(
      [for (final st in s.steps) st.result],
      [
        StepResult.done,
        StepResult.partlyDone,
        StepResult.skipped,
        StepResult.notReached,
      ],
    );
    expect(s.steps[0].withoutCue, 3);
    expect(s.steps[0].withCue, 3);
    expect(s.steps[1].withoutCue, 2);
    expect(s.steps[1].withCue, 1);
    expect(s.steps[2].entry, isNull);
    expect(s.steps[2].reps, 0);
  });

  test('the most frequent cue counts reps per rule of an exercise; a rep '
      'counts once per rule', () {
    final s = RoutineRunSummary.of(
      routine,
      [
        StepOutcome(StepResult.done, entryId: 1),
        StepOutcome(StepResult.done, entryId: 2),
        StepOutcome(StepResult.skipped),
        StepOutcome(StepResult.skipped),
      ],
      entries: {1: wall, 2: squat},
    );
    expect(
      s.mostFrequentCue,
      const FrequentCue(exerciseId: 'wall_slide', ruleId: 'elbows', reps: 3),
    );
  });

  test('the same exercise in two steps adds up; a tie goes to the cue '
      'given first', () {
    final second = _entry(3, 'wall_slide', [
      _set('wall_slide', [
        ['depth'],
        ['depth'],
      ]),
    ]);
    final s = RoutineRunSummary.of(
      routine,
      [
        StepOutcome(StepResult.done, entryId: 1),
        StepOutcome(StepResult.done, entryId: 2),
        StepOutcome(StepResult.done, entryId: 3),
        StepOutcome(StepResult.skipped),
      ],
      entries: {1: wall, 2: squat, 3: second},
    );
    // elbows 3 reps; depth 1 + 2 = 3 reps: elbows was given first.
    expect(
      s.mostFrequentCue,
      const FrequentCue(exerciseId: 'wall_slide', ruleId: 'elbows', reps: 3),
    );
  });

  test('a rule listed twice on one rep still counts that rep once', () {
    final twice = _entry(1, 'wall_slide', [
      _set('wall_slide', [
        ['elbows', 'elbows'],
        ['arch'],
        ['arch'],
      ]),
    ]);
    final s = RoutineRunSummary.of(
      routine,
      [
        StepOutcome(StepResult.done, entryId: 1),
        StepOutcome(StepResult.skipped),
        StepOutcome(StepResult.skipped),
        StepOutcome(StepResult.skipped),
      ],
      entries: {1: twice},
    );
    expect(
      s.mostFrequentCue,
      const FrequentCue(exerciseId: 'wall_slide', ruleId: 'arch', reps: 2),
    );
  });

  test("an entry of another exercise counts as none", () {
    final s = RoutineRunSummary.of(
      routine,
      [
        StepOutcome(StepResult.done, entryId: 2),
        StepOutcome(StepResult.skipped),
        StepOutcome(StepResult.skipped),
        StepOutcome(StepResult.skipped),
      ],
      entries: {2: squat},
    );
    expect(s.steps[0].entry, isNull);
    expect(s.mostFrequentCue, isNull);
  });

  test('no cue, no entries, or an entry that could not be read', () {
    final clean = _entry(1, 'wall_slide', [
      _set('wall_slide', [[], [], []]),
    ]);
    final s = RoutineRunSummary.of(
      routine,
      [
        StepOutcome(StepResult.done, entryId: 1),
        StepOutcome(StepResult.partlyDone),
        StepOutcome(StepResult.done, entryId: 9),
        StepOutcome(StepResult.notReached),
      ],
      entries: {1: clean},
    );
    expect(s.mostFrequentCue, isNull);
    expect(s.exercisesWithSets, 1);
    expect(s.steps[2].entry, isNull);
  });

  test('needs one outcome per step', () {
    expect(
      () =>
          RoutineRunSummary.of(routine, [null, null, null, null], entries: {}),
      throwsArgumentError,
    );
    expect(
      () => RoutineRunSummary.of(routine, [
        StepOutcome(StepResult.skipped),
      ], entries: {}),
      throwsArgumentError,
    );
  });
}
