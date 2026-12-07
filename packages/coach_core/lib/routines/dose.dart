import '../coaching/json_read.dart';
import '../content/exercise_catalogue.dart';

/// The input limits for a dose (D52): set to stop mistakes, not clinical
/// advice. The app's steppers read them to grey out − and +.
abstract final class DoseLimits {
  static const minSets = 1;
  static const maxSets = 5;

  static const minReps = 1;
  static const maxReps = 30;

  static const minHoldSeconds = 5;
  static const maxHoldSeconds = 60;

  static const minRestSeconds = 0;
  static const maxRestSeconds = 180;

  /// Rest is set in steps of this many seconds, from [minRestSeconds].
  static const restStepSeconds = 15;

  static bool setsAllowed(int sets) => sets >= minSets && sets <= maxSets;

  static bool repsAllowed(int reps) => reps >= minReps && reps <= maxReps;

  static bool holdAllowed(int seconds) =>
      seconds >= minHoldSeconds && seconds <= maxHoldSeconds;

  static bool restAllowed(int seconds) =>
      seconds >= minRestSeconds &&
      seconds <= maxRestSeconds &&
      (seconds - minRestSeconds) % restStepSeconds == 0;
}

/// One exercise's dose in a routine, set by the user (D52): sets; reps per
/// set or hold seconds (never both); and rest between sets. Within
/// [DoseLimits].
final class Dose {
  /// Throws [ArgumentError] if both or neither of [reps] and [holdSeconds]
  /// are given, or any value is outside [DoseLimits].
  Dose({
    required this.sets,
    this.reps,
    this.holdSeconds,
    required this.restSeconds,
  }) {
    if ((reps == null) == (holdSeconds == null)) {
      throw ArgumentError('Dose: give either reps or holdSeconds');
    }
    if (!DoseLimits.setsAllowed(sets)) {
      throw ArgumentError.value(
        sets,
        'sets',
        'must be ${DoseLimits.minSets} to ${DoseLimits.maxSets}',
      );
    }
    if (reps case final r? when !DoseLimits.repsAllowed(r)) {
      throw ArgumentError.value(
        r,
        'reps',
        'must be ${DoseLimits.minReps} to ${DoseLimits.maxReps}',
      );
    }
    if (holdSeconds case final h? when !DoseLimits.holdAllowed(h)) {
      throw ArgumentError.value(
        h,
        'holdSeconds',
        'must be ${DoseLimits.minHoldSeconds} to ${DoseLimits.maxHoldSeconds}',
      );
    }
    if (!DoseLimits.restAllowed(restSeconds)) {
      throw ArgumentError.value(
        restSeconds,
        'restSeconds',
        'must be ${DoseLimits.minRestSeconds} to ${DoseLimits.maxRestSeconds} '
            'in steps of ${DoseLimits.restStepSeconds}',
      );
    }
  }

  /// The catalogue default for [exercise] (D52): its sets and reps or hold
  /// time, and the catalogue's rest between sets ([timing]).
  ///
  /// Throws [ArgumentError] if the catalogue default is outside
  /// [DoseLimits]; the shipped catalogue's defaults stay inside them.
  factory Dose.defaultFor(CatalogueExercise exercise, TimingEstimates timing) =>
      Dose(
        sets: exercise.dosage.sets,
        reps: exercise.dosage.reps,
        holdSeconds: exercise.dosage.holdSeconds,
        restSeconds: timing.restSecondsBetweenSets,
      );

  /// Reads what [toJson] wrote. Throws [FormatException] if malformed or
  /// outside [DoseLimits].
  factory Dose.fromJson(Map<String, Object?> json) {
    const type = 'Dose';
    final sets = readInt(json, 'sets', type);
    final reps = readOptionalInt(json, 'reps', type);
    final hold = readOptionalInt(json, 'holdSeconds', type);
    final rest = readInt(json, 'restSeconds', type);
    try {
      return Dose(sets: sets, reps: reps, holdSeconds: hold, restSeconds: rest);
    } on ArgumentError catch (e) {
      throw FormatException('$type: ${e.message} (${e.name ?? ''})', json);
    }
  }

  /// Sets of the exercise, each followed by [restSeconds] of rest.
  final int sets;

  /// Reps per set; null for a hold.
  final int? reps;

  /// Seconds per hold; null for a rep exercise.
  final int? holdSeconds;

  /// Rest between two sets. In a routine it is also the rest before this
  /// exercise starts, after the one before it (D52).
  final int restSeconds;

  bool get isHold => holdSeconds != null;

  /// This dose with the given values changed. Throws [ArgumentError] as
  /// the constructor does.
  Dose copyWith({int? sets, int? reps, int? holdSeconds, int? restSeconds}) =>
      Dose(
        sets: sets ?? this.sets,
        reps: isHold ? null : reps ?? this.reps,
        holdSeconds: isHold ? holdSeconds ?? this.holdSeconds : null,
        restSeconds: restSeconds ?? this.restSeconds,
      );

  /// For storage and the preset file; [Dose.fromJson] reads it back.
  Map<String, Object?> toJson() => {
    'sets': sets,
    if (reps != null) 'reps': reps,
    if (holdSeconds != null) 'holdSeconds': holdSeconds,
    'restSeconds': restSeconds,
  };

  @override
  bool operator ==(Object other) =>
      other is Dose &&
      other.sets == sets &&
      other.reps == reps &&
      other.holdSeconds == holdSeconds &&
      other.restSeconds == restSeconds;

  @override
  int get hashCode => Object.hash(sets, reps, holdSeconds, restSeconds);

  @override
  String toString() =>
      'Dose($sets × ${isHold ? '${holdSeconds}s hold' : '$reps reps'}, '
      'rest ${restSeconds}s)';
}
