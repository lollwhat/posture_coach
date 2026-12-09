/// Words of the routine runner (R3): the change-over and the routine
/// summary. Counts and instructions only, never a grade (NF-6).
library;

import 'package:coach_core/coach_core.dart';

import '../exercise/dose_text.dart';
import '../history/history_text.dart';

/// "Exercise 2 of 4".
String exerciseOfText(int step, int total) => 'Exercise ${step + 1} of $total';

/// The turn card's instruction when the camera view changes before an
/// exercise (R3): "Turn side-on, left side nearest" or "Turn to face the
/// phone".
String turnText(ExerciseDefinition exercise) => switch (exercise.cameraView) {
  CameraView.front => 'Turn to face the phone',
  CameraView.side => switch (exercise.setup.nearSide) {
    final side? => 'Turn side-on, ${side.name} side nearest',
    null => 'Turn side-on to the phone',
  },
};

/// The line under the turn card's instruction.
const turnHintText = 'Keep your whole body in the picture';

/// The "Then …" line naming the exercise after [step], or null after the
/// last: "Then Split squat", "Then Split squat, last of 4".
String? thenText(List<String> names, int step) {
  final next = step + 1;
  if (next >= names.length) return null;
  final last = next == names.length - 1 ? ', last of ${names.length}' : '';
  return 'Then ${names[next]}$last';
}

/// "0:24 rest left".
String restLeftText(String clock) => '$clock rest left';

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
/// "1 × 20 s hold · held 0:40", "Left 8 of 10 reps without a form cue,
/// right at your own pace", "Skipped", "Not reached".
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
  final first = entry.sets.first;
  final coached = first.coachedSide;
  final side = !perSide || coached == null
      ? ''
      // R6: both sides coached, and both counted above.
      : first.secondSide != null
      ? ' (${coached.name} and ${coached.other.name} sides)'
      : ' (${coached.name} side; ${coached.other.name} side at your own pace)';
  final setsPart = entry.sets.length == s.step.dose.sets ? dose : sets;
  return '$setsPart · $what$side';
}

/// "“Keep your elbows level”, on 3 reps of Wall slide". A count only.
String frequentCueText(String cue, int reps, String exerciseName) =>
    '“$cue”, on ${countText(reps, 'rep')} of $exerciseName';

String _clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
