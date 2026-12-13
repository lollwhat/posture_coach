/// Words of the routine runner (R3): the change-over and the routine
/// summary. Counts and instructions only, never a grade (NF-6).
library;

import 'package:coach_core/coach_core.dart';

import '../exercise/dose_text.dart';
import '../history/history_text.dart';

/// "Exercise 2 of 4".
String exerciseOfText(int step, int total) => 'Exercise ${step + 1} of $total';

/// The starting orientation for the camera, including the configured stance.
String positioningText(ExerciseDefinition exercise, {required Side? side}) {
  if (exercise.id == 'wall_slide') {
    return 'Back against the wall, facing the phone';
  }
  if (exercise.cameraView == CameraView.front) return 'Face the phone';
  if (side == null) return 'Stand side-on to the phone';
  final foot = exercise.setup.leadingFootFor(side);
  final front = foot == null ? '' : ', ${foot.name} foot forward';
  final name = side.name;
  return '${name[0].toUpperCase()}${name.substring(1)} side toward phone$front';
}

/// The "Then …" line naming the exercise after [step], or null after the
/// last: "Then Split squat", "Then Split squat, last of 4".
String? thenText(List<String> names, int step) {
  final next = step + 1;
  if (next >= names.length) return null;
  final last = next == names.length - 1 ? ', last of ${names.length}' : '';
  return 'Then ${names[next]}$last';
}

/// "Finished Thu 10 Dec" or "Ended Thu 10 Dec", in local time.
String runEndText(DateTime at, {required bool endedEarly}) {
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final l = at.toLocal();
  return '${endedEarly ? 'Ended' : 'Finished'} '
      '${weekdays[l.weekday - 1]} ${shortDateText(l)}';
}

/// "1 set", "5 sets"; "1 rep", "64 reps".
String countText(int n, String one) => '$n $one${n == 1 ? '' : 's'}';

/// One step's line in the routine summary (R3): its dose and what was
/// done, or why nothing was: "2 × 12 · 22 of 24 reps without a form cue",
/// "1 × 20 s hold · held 0:40", "Skipped", "Not reached".
String stepLineText(StepSummary s, {required bool perSide}) {
  switch (s.result) {
    case StepResult.skipped:
      return 'Skipped';
    case StepResult.notReached:
      return 'Not reached';
    case StepResult.done || StepResult.partlyDone:
      break;
  }
  final entry = s.entry;
  if (entry == null) return 'Ended before a set was saved';
  final dose = doseText(s.step.dose, perSide: false);
  final sets = '${entry.sets.length} of ${s.step.dose.sets} sets';
  final what = s.isHold
      ? 'held ${_clock(s.held.inSeconds)}'
      : repsWithoutCueText(s.withoutCue, s.reps);
  final setsPart = entry.sets.length == s.step.dose.sets ? dose : sets;
  final sides = perSide ? _stepSidesText(entry.sets) : '';
  return '$setsPart · $what$sides';
}

String _stepSidesText(List<CompletedSet> sets) {
  final tracked = <Side>{};
  final outcomes = <Side, Map<String, int>>{};
  for (final set in sets) {
    final side = set.coachedSide ?? set.selfReported?.side.other;
    if (side == null) continue;
    tracked.add(side);
    if (set.secondSide != null) {
      tracked.add(side.other);
      continue;
    }
    final outcome = switch (set.selfReported?.done) {
      true => 'done',
      false => 'skipped',
      null => 'not recorded',
    };
    outcomes
        .putIfAbsent(side.other, () => {})
        .update(outcome, (count) => count + 1, ifAbsent: () => 1);
  }
  if (tracked.isEmpty) return '';
  final names = tracked.map((side) => side.name).join(' and ');
  final trackedSides = '$names ${tracked.length == 1 ? 'side' : 'sides'}';
  if (outcomes.isEmpty) return ' ($trackedSides)';

  final parts = [
    '$trackedSides tracked',
    for (final MapEntry(key: side, value: counts) in outcomes.entries)
      '${side.name} side (self-reported): ${[
        for (final outcome in ['done', 'skipped', 'not recorded'])
          if (counts[outcome] case final count?) count == sets.length ? outcome : '$count $outcome',
      ].join(', ')}',
  ];
  return ' (${parts.join('. ')})';
}

/// "“Keep your elbows level”, on 3 reps of Wall slide". A count only.
String frequentCueText(String cue, int reps, String exerciseName) =>
    '“$cue”, on ${countText(reps, 'rep')} of $exerciseName';

String _clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
