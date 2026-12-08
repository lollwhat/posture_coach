import 'package:coach_core/coach_core.dart';

import '../home/home_content.dart';
import '../exercises/library.dart';
import 'run_controller.dart';

/// A three-step sample routine for the developer's iPhone check of R3,
/// until R4's builder and presets exist: wall slide (front), split squat
/// (side, so the turn card shows), wall slide again (front), each at its
/// catalogue dose. Null if the content is not loaded or an exercise is not
/// in the library. Reached from the developer screens only.
RoutineRunRequest? sampleRoutineRun(HomeContentGate? gate) {
  if (gate is! HomeContentReady) return null;
  final content = gate.content;
  const ids = ['wall_slide', 'split_squat', 'wall_slide'];
  final exercises = <RunExercise>[];
  final steps = <RoutineStep>[];
  for (final id in ids) {
    final found = libraryExercise(content, id);
    if (found == null) return null;
    exercises.add((catalogue: found.catalogue, exercise: found.exercise));
    steps.add(
      RoutineStep(
        exerciseId: id,
        dose: Dose.defaultFor(found.catalogue, content.catalogue.timing),
      ),
    );
  }
  return RoutineRunRequest(
    routine: Routine(name: 'Sample routine', steps: steps),
    exercises: exercises,
  );
}
