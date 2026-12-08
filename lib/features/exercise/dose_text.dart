import 'package:coach_core/coach_core.dart';

/// A dose in short form (D52, D54 mockups): "2 × 10", "1 × 20 s hold",
/// "1 × 10 each side"; with [withRest] also "· 30 s rest" (or "· no
/// rest"). Counts the user chose, never a grade (NF-6).
String doseText(Dose dose, {required bool perSide, bool withRest = false}) {
  final each = perSide ? ' each side' : '';
  final amount = switch (dose) {
    Dose(:final holdSeconds?) => '${dose.sets} × $holdSeconds s hold',
    Dose(:final reps) => '${dose.sets} × $reps',
  };
  final rest = !withRest
      ? ''
      : dose.restSeconds == 0
      ? ' · no rest'
      : ' · ${dose.restSeconds} s rest';
  return '$amount$each$rest';
}

/// [doseText] for screen readers, in words: "2 sets of 10 reps on each
/// side, 30 seconds rest between sets".
String doseSpokenText(
  Dose dose, {
  required bool perSide,
  bool withRest = false,
}) {
  final sets = '${dose.sets} ${dose.sets == 1 ? 'set' : 'sets'}';
  final amount = switch (dose) {
    Dose(:final holdSeconds?) => '$sets, hold for $holdSeconds seconds',
    Dose(:final reps!) => '$sets of $reps ${reps == 1 ? 'rep' : 'reps'}',
  };
  final each = perSide ? ' on each side' : '';
  final rest = !withRest
      ? ''
      : dose.restSeconds == 0
      ? ', no rest between sets'
      : ', ${dose.restSeconds} seconds rest between sets';
  return '$amount$each$rest';
}
