import 'package:coach_core/coach_core.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../exercises/library.dart';
import 'run_controller.dart';

/// The run request for [routine] (R3, R4), with each step's library
/// exercise; [presetId] when it is that preset. Null if a step's exercise
/// is not in [content]'s library: the run route would refuse it.
RoutineRunRequest? routineRunRequest(
  HomeContent content,
  Routine routine, {
  String? presetId,
}) {
  final exercises = <RunExercise>[];
  for (final step in routine.steps) {
    final found = libraryExercise(content, step.exerciseId);
    if (found == null) return null;
    exercises.add((catalogue: found.catalogue, exercise: found.exercise));
  }
  return RoutineRunRequest(
    routine: routine,
    exercises: exercises,
    presetId: presetId,
  );
}

/// Starts [request] from Home's routine card or the builder's Start: a
/// routine of more than one step opens Ready first, to reorder it (R7);
/// one step has nothing to reorder and goes straight to the run
/// (developer's decision, 9 Dec).
void startRoutineRun(BuildContext context, RoutineRunRequest request) {
  context.push<void>(
    request.routine.steps.length > 1 ? Routes.ready : Routes.run,
    extra: request,
  );
}
