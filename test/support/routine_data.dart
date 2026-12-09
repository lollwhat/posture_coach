import 'package:coach_core/coach_core.dart';
import 'package:posture_coach/features/history/user_data_store.dart';

/// A step of [exerciseId] at [sets] × 10 reps, 30 s rest.
RoutineStep testStep(String exerciseId, {int sets = 1}) => RoutineStep(
  exerciseId: exerciseId,
  dose: Dose(sets: sets, reps: 10, restSeconds: 30),
);

/// Stores a routine named [name] of [exerciseIds] at [at] and returns it
/// with its id.
Future<Routine> storeRoutine(
  UserDataStore store,
  String name,
  List<String> exerciseIds, {
  required DateTime at,
  int sets = 1,
}) async {
  final routine = Routine(
    name: name,
    steps: [for (final id in exerciseIds) testStep(id, sets: sets)],
  );
  final id = await store.routines.save(routine, at);
  return routine.copyWith(id: id);
}

/// Stores a run of [routine] started at [at]: every step skipped, then
/// finished a minute later, or, with [finished] false, ended early.
Future<int> storeRoutineRun(
  UserDataStore store,
  Routine routine, {
  required DateTime at,
  String? presetId,
  bool finished = true,
}) async {
  final runs = store.routineRuns;
  final id = await runs.startRun(routine, at, presetId: presetId);
  final end = at.add(const Duration(minutes: 1));
  if (!finished) {
    await runs.endEarly(id, end);
    return id;
  }
  for (var i = 0; i < routine.steps.length; i++) {
    await runs.recordStep(id, i, StepOutcome(StepResult.skipped));
  }
  await runs.finishRun(id, end);
  return id;
}
