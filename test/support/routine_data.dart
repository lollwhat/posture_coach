import 'package:coach_core/coach_core.dart';
import 'package:posture_coach/features/history/user_data_store.dart';

import 'test_content.dart';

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

/// Stores a run of [routine] started at [at]: the first step done with a
/// saved set, the others skipped, then finished a minute later; or, with
/// [finished] false, ended early after that first step. Since 10 Dec Home counts only runs with
/// a saved set (developer's decision), as History lists them.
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
  final set = testSet(routine.steps.first.exerciseId, at: at);
  final entryId = await store.exerciseHistory.startEntry(set);
  await store.exerciseHistory.finishEntry(entryId, set.finishedAt);
  await runs.recordStep(id, 0, StepOutcome(StepResult.done, entryId: entryId));
  if (!finished) {
    await runs.endEarly(id, end);
    return id;
  }
  for (var i = 1; i < routine.steps.length; i++) {
    await runs.recordStep(id, i, StepOutcome(StepResult.skipped));
  }
  await runs.finishRun(id, end);
  return id;
}

/// How a stored test run ends (R5).
enum TestRunEnd { finished, endedEarly, unfinished, inProgress }

/// Stores a run of [routine] started at [at], recording [steps] in order:
/// each its result and the sets of the entry it made (none: no entry).
/// Then [end]: finished (every step must be given), ended early (later
/// steps not reached), unfinished (the app was closed: the next step is
/// partly done without an entry, later ones not reached) or left in
/// progress. Returns the run id.
Future<int> storeRunWithSteps(
  UserDataStore store,
  Routine routine, {
  required DateTime at,
  required List<(StepResult, List<CompletedSet>)> steps,
  TestRunEnd end = TestRunEnd.finished,
  String? presetId,
  bool single = false,
}) async {
  final runs = store.routineRuns;
  final history = store.exerciseHistory;
  final id = await runs.startRun(
    routine,
    at,
    presetId: presetId,
    single: single,
  );
  for (final (i, (result, sets)) in steps.indexed) {
    int? entryId;
    if (sets.isNotEmpty) {
      entryId = await history.startEntry(sets.first);
      for (final set in sets.skip(1)) {
        await history.addSet(entryId, set);
      }
      await history.finishEntry(entryId, sets.last.finishedAt);
    }
    await runs.recordStep(id, i, StepOutcome(result, entryId: entryId));
  }
  final endAt = at.add(const Duration(minutes: 30));
  switch (end) {
    case TestRunEnd.finished:
      await runs.finishRun(id, endAt);
    case TestRunEnd.endedEarly:
      await runs.endEarly(id, endAt);
    case TestRunEnd.unfinished:
      await runs.closeUnfinished();
    case TestRunEnd.inProgress:
      break;
  }
  return id;
}
