import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/routines/run_text.dart';

final _t = DateTime(2026, 12, 9, 9);

CompletedSet _side(
  Side? side,
  int reps, {
  bool? reportedDone,
  Duration? held,
}) => CompletedSet(
  exerciseId: 'lift',
  exerciseName: 'Lift',
  startedAt: _t,
  finishedAt: _t,
  isHold: held != null,
  held: held ?? Duration.zero,
  coachedSide: side,
  selfReported: reportedDone == null
      ? null
      : SelfReportedSide(side: side?.other ?? Side.right, done: reportedDone),
  reps: [
    for (var i = 1; i <= reps; i++)
      RepResult(
        number: i,
        completedAt: Duration(seconds: i),
        flaggedRules: const [],
      ),
  ],
);

StepSummary _summary(
  List<CompletedSet> sets, {
  StepResult result = StepResult.done,
  Dose? dose,
}) => StepSummary(
  step: RoutineStep(
    exerciseId: 'lift',
    dose: dose ?? Dose(sets: sets.length.clamp(1, 5), reps: 2, restSeconds: 30),
  ),
  result: result,
  entry: sets.isEmpty
      ? null
      : ExerciseEntry(
          exerciseId: 'lift',
          exerciseName: 'Lift',
          startedAt: _t,
          sets: sets,
        ),
);

/// The routine summary's line for a per-side step (D29, R6).
void main() {
  for (final (reported, outcome) in [
    (true, 'done'),
    (false, 'skipped'),
    (null, 'not recorded'),
  ]) {
    test('one coached side with other side $outcome across all sets', () {
      final line = stepLineText(
        _summary([
          _side(Side.left, 2, reportedDone: reported),
          _side(Side.left, 2, reportedDone: reported),
        ]),
        perSide: true,
      );
      expect(line, contains('4 of 4 reps without a form cue'));
      expect(
        line,
        endsWith('(left side tracked. right side (self-reported): $outcome)'),
      );
    });
  }

  test(
    'mixed reports count each saved set, including legacy and zero reps',
    () {
      final line = stepLineText(
        _summary(
          [
            _side(Side.left, 0),
            _side(null, 2, reportedDone: true),
            _side(Side.left, 2, reportedDone: false),
            _side(Side.left, 1, reportedDone: true),
          ],
          dose: Dose(sets: 5, reps: 2, restSeconds: 30),
          result: StepResult.partlyDone,
        ),
        perSide: true,
      );
      expect(
        line,
        '4 of 5 sets · 5 of 5 reps without a form cue '
        '(left side tracked. right side (self-reported): '
        '2 done, 1 skipped, 1 not recorded)',
      );
    },
  );

  test('zero counted reps still show a recorded skip for the other side', () {
    final line = stepLineText(
      _summary([_side(Side.right, 0, reportedDone: false)]),
      perSide: true,
    );
    expect(line, contains('no reps counted'));
    expect(
      line,
      endsWith('(right side tracked. left side (self-reported): skipped)'),
    );
  });

  test('single-side and hold measurements keep their original wording', () {
    final single = stepLineText(_summary([_side(null, 1)]), perSide: false);
    expect(single, endsWith('1 of 1 rep without a form cue'));
    final hold = stepLineText(
      _summary([
        _side(null, 0, held: const Duration(seconds: 20)),
      ], dose: Dose(sets: 1, holdSeconds: 20, restSeconds: 30)),
      perSide: false,
    );
    expect(hold, endsWith('held 0:20'));
  });

  test('steps without entries retain their distinct outcomes', () {
    for (final (result, text) in [
      (StepResult.skipped, 'Skipped'),
      (StepResult.notReached, 'Not reached'),
      (StepResult.partlyDone, 'Ended before a set was saved'),
    ]) {
      expect(stepLineText(_summary([], result: result), perSide: true), text);
    }
  });

  test('both sides coached: both named, both counted (R6)', () {
    final line = stepLineText(
      _summary([_side(Side.left, 2).withSecondSide(_side(Side.right, 2))]),
      perSide: true,
    );
    expect(line, endsWith('(left and right sides)'));
    expect(line, isNot(contains('own pace')));
    expect(line, contains('4'));
  });
}
