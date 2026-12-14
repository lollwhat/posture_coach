import 'package:coach_core/coach_core.dart';

/// D52: a step's rest also runs before it when another step precedes
/// it. Once change-over opens, that rest is already over.
String? restTiming(Dose dose, {required bool followsExercise}) {
  if (!followsExercise) return dose.sets > 1 ? 'between sets' : null;
  return dose.sets > 1
      ? 'before this exercise and between sets'
      : 'before this exercise';
}

String _rest(Dose dose, {required bool followsExercise, required bool spoken}) {
  final timing = restTiming(dose, followsExercise: followsExercise);
  if (timing == null) return '';
  final unit = spoken ? 'seconds' : 's';
  final duration = dose.restSeconds == 0 ? 'no' : '${dose.restSeconds} $unit';
  // Keep draggable rows compact. The editor and spoken label spell out
  // which intervals use this duration.
  return spoken ? ', $duration rest $timing' : ' · $duration rest';
}

/// A dose in short form (D52), with only applicable rest intervals.
String doseText(
  Dose dose, {
  required bool perSide,
  bool followsExercise = false,
  bool withRest = false,
}) {
  final each = perSide ? ' each side' : '';
  final amount = switch (dose) {
    Dose(:final holdSeconds?) => '${dose.sets} × $holdSeconds s hold',
    Dose(:final reps) => '${dose.sets} × $reps',
  };
  final rest = withRest
      ? _rest(dose, followsExercise: followsExercise, spoken: false)
      : '';
  return '$amount$each$rest';
}

/// [doseText] for screen readers, in words: "2 sets of 10 reps on each
/// side, 30 seconds rest between sets".
String doseSpokenText(
  Dose dose, {
  required bool perSide,
  bool followsExercise = false,
  bool withRest = false,
}) {
  final sets = '${dose.sets} ${dose.sets == 1 ? 'set' : 'sets'}';
  final amount = switch (dose) {
    Dose(:final holdSeconds?) => '$sets, hold for $holdSeconds seconds',
    Dose(:final reps!) => '$sets of $reps ${reps == 1 ? 'rep' : 'reps'}',
  };
  final each = perSide ? ' on each side' : '';
  final rest = withRest
      ? _rest(dose, followsExercise: followsExercise, spoken: true)
      : '';
  return '$amount$each$rest';
}
