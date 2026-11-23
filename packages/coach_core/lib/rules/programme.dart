import '../coaching/json_read.dart';
import 'programme_rule_table.dart';

/// One exercise in a generated programme, with its dosage and the reasons it
/// is there.
final class ProgrammeExercise {
  /// Throws [ArgumentError] if there is no non-blank reason (RE-2).
  ProgrammeExercise({
    required this.exerciseId,
    required this.name,
    required this.block,
    required this.sets,
    required List<String> reasons,
    required this.estimatedSeconds,
    this.region,
    this.reps,
    this.holdSeconds,
    this.perSide = false,
  }) : reasons = List.unmodifiable(reasons) {
    if (this.reasons.isEmpty || this.reasons.any((r) => r.trim().isEmpty)) {
      throw ArgumentError.value(
        reasons,
        'reasons',
        'Every programme exercise needs a reason',
      );
    }
  }

  /// Reads what [toJson] wrote. Throws [FormatException] if [json] is
  /// malformed, or [ArgumentError] if it has no reason.
  factory ProgrammeExercise.fromJson(Map<String, Object?> json) =>
      ProgrammeExercise(
        exerciseId: readString(json, 'exerciseId', 'Programme exercise'),
        name: readString(json, 'name', 'Programme exercise'),
        region: switch (json['region']) {
          null => null,
          final String s => s,
          _ => throw const FormatException(
            'Programme exercise: "region" must be a string',
          ),
        },
        block: ExerciseBlock.fromName(
          readString(json, 'block', 'Programme exercise'),
        ),
        sets: readInt(json, 'sets', 'Programme exercise'),
        reps: readOptionalInt(json, 'reps', 'Programme exercise'),
        holdSeconds: readOptionalInt(json, 'holdSeconds', 'Programme exercise'),
        perSide: switch (json['perSide']) {
          final bool b => b,
          _ => throw const FormatException(
            'Programme exercise: "perSide" must be true or false',
          ),
        },
        reasons: readStrings(json, 'reasons', 'Programme exercise'),
        estimatedSeconds: readInt(
          json,
          'estimatedSeconds',
          'Programme exercise',
        ),
      );

  /// For storage; [ProgrammeExercise.fromJson] reads it back.
  Map<String, Object?> toJson() => {
    'exerciseId': exerciseId,
    'name': name,
    'region': region,
    'block': block.name,
    'sets': sets,
    'reps': reps,
    'holdSeconds': holdSeconds,
    'perSide': perSide,
    'reasons': reasons,
    'estimatedSeconds': estimatedSeconds,
  };

  final String exerciseId;
  final String name;

  /// Null for a general exercise.
  final String? region;
  final ExerciseBlock block;
  final int sets;

  /// Reps per set; null for a hold.
  final int? reps;

  /// Seconds per hold; null for a rep exercise.
  final int? holdSeconds;

  /// Whether each set is done once on each side.
  final bool perSide;

  /// Why the exercise is here and why it has this volume, in plain words
  /// about what the user said. Never empty. Unmodifiable.
  final List<String> reasons;

  /// [reasons] as one piece of text (RE-2).
  String get reason => reasons.join(' ');

  final int estimatedSeconds;

  @override
  bool operator ==(Object other) =>
      other is ProgrammeExercise &&
      other.exerciseId == exerciseId &&
      other.name == name &&
      other.region == region &&
      other.block == block &&
      other.sets == sets &&
      other.reps == reps &&
      other.holdSeconds == holdSeconds &&
      other.perSide == perSide &&
      other.estimatedSeconds == estimatedSeconds &&
      _listEquals(other.reasons, reasons);

  @override
  int get hashCode => Object.hash(
    exerciseId,
    name,
    region,
    block,
    sets,
    reps,
    holdSeconds,
    perSide,
    estimatedSeconds,
    Object.hashAll(reasons),
  );

  @override
  String toString() =>
      '$exerciseId x$sets (${reps != null ? '$reps reps' : '${holdSeconds}s'})';
}

/// The ordered exercises generated for one intake (spec section 8).
///
/// The same answers and rule table always give an equal programme (RE-1), so
/// it holds no id or creation date; storage adds those when it saves one.
final class Programme {
  Programme({
    required this.ruleTableVersion,
    required this.sessionSeconds,
    required List<ProgrammeExercise> exercises,
    List<String> omittedForTime = const [],
    List<String> omittedWithoutCoaching = const [],
  }) : exercises = List.unmodifiable(exercises),
       omittedForTime = List.unmodifiable(omittedForTime),
       omittedWithoutCoaching = List.unmodifiable(omittedWithoutCoaching);

  /// Reads what [toJson] wrote. Throws [FormatException] if [json] is
  /// malformed.
  factory Programme.fromJson(Map<String, Object?> json) => Programme(
    ruleTableVersion: readString(json, 'ruleTableVersion', 'Programme'),
    sessionSeconds: readInt(json, 'sessionSeconds', 'Programme'),
    exercises: [
      for (final e in readMaps(json, 'exercises', 'Programme'))
        ProgrammeExercise.fromJson(e),
    ],
    omittedForTime: readStrings(json, 'omittedForTime', 'Programme'),
    omittedWithoutCoaching: readStrings(
      json,
      'omittedWithoutCoaching',
      'Programme',
    ),
  );

  /// For storage; [Programme.fromJson] reads it back.
  Map<String, Object?> toJson() => {
    'ruleTableVersion': ruleTableVersion,
    'sessionSeconds': sessionSeconds,
    'exercises': [for (final e in exercises) e.toJson()],
    'omittedForTime': omittedForTime,
    'omittedWithoutCoaching': omittedWithoutCoaching,
  };

  /// The rule table this programme was built from (RE-5).
  final String ruleTableVersion;

  /// The session time the user stated, in seconds (RE-4).
  final int sessionSeconds;

  /// In the order they are done. Unmodifiable. Empty when none of the
  /// exercises the rules chose can be coached (D16).
  final List<ProgrammeExercise> exercises;

  /// Ids of exercises the rules chose but that were left out to fit
  /// [sessionSeconds]. Unmodifiable.
  final List<String> omittedForTime;

  /// Ids of exercises the rules chose but that were left out because the app
  /// has no coaching data for them (D16). Unmodifiable.
  final List<String> omittedWithoutCoaching;

  /// Estimated length of the whole session. The rule engine never builds a
  /// programme where this is above [sessionSeconds] (RE-4).
  int get estimatedSeconds =>
      exercises.fold(0, (sum, e) => sum + e.estimatedSeconds);

  @override
  bool operator ==(Object other) =>
      other is Programme &&
      other.ruleTableVersion == ruleTableVersion &&
      other.sessionSeconds == sessionSeconds &&
      _listEquals(other.exercises, exercises) &&
      _listEquals(other.omittedForTime, omittedForTime) &&
      _listEquals(other.omittedWithoutCoaching, omittedWithoutCoaching);

  @override
  int get hashCode => Object.hash(
    ruleTableVersion,
    sessionSeconds,
    Object.hashAll(exercises),
    Object.hashAll(omittedForTime),
    Object.hashAll(omittedWithoutCoaching),
  );

  @override
  String toString() => 'Programme(v$ruleTableVersion, $exercises)';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
