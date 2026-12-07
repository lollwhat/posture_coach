import 'package:coach_core/coach_core.dart';

/// A routine of [steps] wall slides, for run tests.
Routine routineOf(int steps) => Routine(
  name: 'r',
  steps: List.generate(
    steps,
    (_) => RoutineStep(
      exerciseId: 'wall_slide',
      dose: Dose(sets: 1, reps: 10, restSeconds: 30),
    ),
  ),
);
