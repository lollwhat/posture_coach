import '../coaching/json_read.dart';
import '../rules/content_status.dart';

/// How much of an exercise one set holds: reps, or a timed hold. How many
/// sets the user does comes from the exercise's set level (D30), not from
/// here.
final class Dosage {
  Dosage({this.reps, this.holdSeconds, this.perSide = false}) {
    if ((reps == null) == (holdSeconds == null)) {
      throw const FormatException(
        'Dosage: give either "reps" or "holdSeconds"',
      );
    }
    if ((reps ?? holdSeconds)! <= 0) {
      throw const FormatException(
        'Dosage: reps or holdSeconds must be above zero',
      );
    }
  }

  factory Dosage.fromJson(Map<String, Object?> json) => Dosage(
    reps: readOptionalInt(json, 'reps', 'Dosage'),
    holdSeconds: readOptionalInt(json, 'holdSeconds', 'Dosage'),
    perSide: switch (json['perSide']) {
      null => false,
      final bool b => b,
      _ => throw const FormatException('Dosage: "perSide" must be true/false'),
    },
  );

  /// Reps per set; null for a hold.
  final int? reps;

  /// Seconds per hold; null for a rep exercise.
  final int? holdSeconds;

  /// Whether each set is done once on each side.
  final bool perSide;
}

/// One exercise's name and dosage, as shown on the home and exercise
/// screens. Its coaching data (rep detection, form rules) lives separately
/// in the exercise files, under the same id.
final class CatalogueExercise {
  CatalogueExercise({
    required this.id,
    required this.name,
    required this.dosage,
    required this.status,
    required this.source,
  }) {
    checkId(id, 'Exercise');
  }

  factory CatalogueExercise.fromJson(Map<String, Object?> json) =>
      CatalogueExercise(
        id: readString(json, 'id', 'Exercise'),
        name: readText(json, 'name', 'Exercise'),
        dosage: Dosage.fromJson(readMap(json, 'dosage', 'Exercise')),
        status: ContentStatus.fromName(readString(json, 'status', 'Exercise')),
        source: readText(json, 'source', 'Exercise'),
      );

  final String id;

  /// Shown to the user.
  final String name;

  final Dosage dosage;

  /// Review status of the dosage.
  final ContentStatus status;

  /// Where the dosage came from.
  final String source;
}

/// The rest between two sets of one exercise (D30). A developer estimate,
/// not a prescription.
final class TimingEstimates {
  TimingEstimates({
    required this.restSecondsBetweenSets,
    required this.status,
    required this.source,
  }) {
    if (restSecondsBetweenSets < 0) {
      throw const FormatException('timing: rest must not be negative');
    }
  }

  factory TimingEstimates.fromJson(Map<String, Object?> json) =>
      TimingEstimates(
        restSecondsBetweenSets: readInt(
          json,
          'restSecondsBetweenSets',
          'timing',
        ),
        status: ContentStatus.fromName(readString(json, 'status', 'timing')),
        source: readText(json, 'source', 'timing'),
      );

  final int restSecondsBetweenSets;
  final ContentStatus status;
  final String source;
}

/// The exercise catalogue, loaded from one JSON file (RE-3): each exercise's
/// name and dosage and the rest between sets, under one version.
final class ExerciseCatalogue {
  ExerciseCatalogue({
    required this.version,
    required this.status,
    required this.timing,
    required List<CatalogueExercise> exercises,
  }) : exercises = Map.unmodifiable({for (final e in exercises) e.id: e}) {
    if (version.isEmpty) {
      throw const FormatException('exercise catalogue: empty version');
    }
    if (this.exercises.length != exercises.length) {
      throw const FormatException('exercise catalogue: an exercise id repeats');
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory ExerciseCatalogue.fromJson(Map<String, Object?> json) {
    const type = 'exercise catalogue';
    return ExerciseCatalogue(
      version: readString(json, 'catalogueVersion', type),
      status: ContentStatus.fromName(readString(json, 'status', type)),
      timing: TimingEstimates.fromJson(readMap(json, 'timing', type)),
      exercises: [
        for (final e in readMaps(json, 'exercises', type))
          CatalogueExercise.fromJson(e),
      ],
    );
  }

  /// Parses the catalogue file. Throws [FormatException] if malformed.
  factory ExerciseCatalogue.parse(String source) =>
      ExerciseCatalogue.fromJson(decodeJsonMap(source, 'exercise catalogue'));

  final String version;

  /// The file's own status. See [isPlaceholder].
  final ContentStatus status;

  final TimingEstimates timing;

  /// The catalogue by exercise id. Unmodifiable.
  final Map<String, CatalogueExercise> exercises;

  /// Whether the file, or anything in it, is still placeholder content. Such
  /// content must not reach users (D19).
  bool get isPlaceholder =>
      status == ContentStatus.placeholder ||
      timing.status == ContentStatus.placeholder ||
      exercises.values.any((e) => e.status == ContentStatus.placeholder);
}
