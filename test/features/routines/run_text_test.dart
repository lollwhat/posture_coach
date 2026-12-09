import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/routines/run_text.dart';

final _t = DateTime(2026, 12, 9, 9);

CompletedSet _side(Side side, int reps) => CompletedSet(
  exerciseId: 'lift',
  exerciseName: 'Lift',
  startedAt: _t,
  finishedAt: _t,
  isHold: false,
  held: Duration.zero,
  coachedSide: side,
  reps: [
    for (var i = 1; i <= reps; i++)
      RepResult(
        number: i,
        completedAt: Duration(seconds: i),
        flaggedRules: const [],
      ),
  ],
);

StepSummary _summary(CompletedSet set) => StepSummary(
  step: RoutineStep(
    exerciseId: 'lift',
    dose: Dose(sets: 1, reps: 2, restSeconds: 30),
  ),
  result: StepResult.done,
  entry: ExerciseEntry(
    exerciseId: 'lift',
    exerciseName: 'Lift',
    startedAt: _t,
    sets: [set],
  ),
);

/// The routine summary's line for a per-side step (D29, R6).
void main() {
  test('one coached side: the other side at the user\'s own pace', () {
    expect(
      stepLineText(_summary(_side(Side.left, 2)), perSide: true),
      endsWith('(left side; right side at your own pace)'),
    );
  });

  test('both sides coached: both named, both counted (R6)', () {
    final line = stepLineText(
      _summary(_side(Side.left, 2).withSecondSide(_side(Side.right, 2))),
      perSide: true,
    );
    expect(line, endsWith('(left and right sides)'));
    expect(line, isNot(contains('own pace')));
    expect(line, contains('4'));
  });
}
