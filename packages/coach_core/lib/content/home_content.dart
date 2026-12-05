import '../coaching/exercise.dart';
import '../coaching/json_read.dart';
import '../rules/content_status.dart';
import '../rules/programme_rule_table.dart';

/// The home screen's body parts, in order, each with its exercises (D40,
/// D43(b)). Loaded from `assets/programme/home.json` (RE-3).
///
/// Holds ids only: an exercise's name, dosage and `perSide` come from the
/// programme catalogue, and its coaching data and learn note from its
/// exercise file. [HomeContent] checks that the three fit together.
final class HomeCatalogue {
  HomeCatalogue({
    required this.version,
    required this.status,
    required this.source,
    required List<BodyPart> bodyParts,
  }) : bodyParts = List.unmodifiable(bodyParts) {
    if (version.trim().isEmpty) {
      throw const FormatException('home: empty version');
    }
    if (this.bodyParts.isEmpty) {
      throw const FormatException('home: needs at least one body part');
    }
    final ids = <String>{};
    final exercises = <String>{};
    for (final part in this.bodyParts) {
      if (!ids.add(part.id)) {
        throw FormatException('home: body part "${part.id}" repeats');
      }
      for (final e in part.exerciseIds) {
        if (!exercises.add(e)) {
          throw FormatException('home: exercise "$e" is listed more than once');
        }
      }
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory HomeCatalogue.fromJson(Map<String, Object?> json) {
    const type = 'home';
    return HomeCatalogue(
      version: readString(json, 'version', type),
      status: ContentStatus.fromName(readString(json, 'status', type)),
      source: readText(json, 'source', type),
      bodyParts: [
        for (final p in readMaps(json, 'bodyParts', type)) BodyPart.fromJson(p),
      ],
    );
  }

  /// Parses the home file. Throws [FormatException] if malformed.
  factory HomeCatalogue.parse(String source) =>
      HomeCatalogue.fromJson(decodeJsonMap(source, 'home'));

  final String version;

  /// The file's own status (D19).
  final ContentStatus status;

  /// Where the structure comes from. A developer note, never shown.
  final String source;

  /// In display order. Unmodifiable.
  final List<BodyPart> bodyParts;

  bool get isPlaceholder => status == ContentStatus.placeholder;
}

/// One body-part card on the home screen (D43(b)).
final class BodyPart {
  BodyPart({
    required this.id,
    required this.label,
    required List<String> exerciseIds,
  }) : exerciseIds = List.unmodifiable(exerciseIds) {
    checkId(id, 'Body part');
    if (label.trim().isEmpty) {
      throw FormatException('home: body part "$id" has an empty label');
    }
    if (this.exerciseIds.isEmpty) {
      throw FormatException('home: body part "$id" has no exercises');
    }
  }

  factory BodyPart.fromJson(Map<String, Object?> json) => BodyPart(
    id: readString(json, 'id', 'Body part'),
    label: readText(json, 'label', 'Body part'),
    exerciseIds: readStrings(json, 'exercises', 'Body part'),
  );

  /// Stable identifier, snake_case.
  final String id;

  /// The card's title, e.g. "Shoulders and upper back".
  final String label;

  /// In display order. Unmodifiable.
  final List<String> exerciseIds;
}

/// Everything the home and exercise screens read, loaded together so a
/// mismatch stops the app at load time (D19): the home catalogue, the
/// programme catalogue and the exercise files.
///
/// Does not need the intake questionnaire.
final class HomeContent {
  /// Throws [FormatException] if a home exercise is missing from the
  /// programme catalogue, has no coaching file (D16, D40: only coached
  /// exercises are offered), has no learn note (D42), or has a learn note
  /// naming a disabled form rule (a check the app does not make).
  HomeContent({
    required this.home,
    required this.catalogue,
    required this.exercises,
  }) {
    for (final part in home.bodyParts) {
      for (final id in part.exerciseIds) {
        if (!catalogue.exercises.containsKey(id)) {
          throw FormatException(
            'home: body part "${part.id}" lists "$id", which is not in the '
            'programme catalogue',
          );
        }
        final exercise = exercises.exercises[id];
        if (exercise == null) {
          throw FormatException(
            'home: body part "${part.id}" lists "$id", which has no '
            'coaching file',
          );
        }
        final learn = exercise.learn;
        if (learn == null) {
          throw FormatException('home: "$id" has no learn note');
        }
        for (final m in learn.mistakes) {
          // Never throws: ExerciseDefinition rejects a mistake for an
          // unknown rule.
          final rule = exercise.rules.firstWhere((r) => r.id == m.ruleId);
          if (!rule.enabled) {
            throw FormatException(
              'home: "$id" learn note names rule "${m.ruleId}", which is '
              'disabled, so no cue watches for it',
            );
          }
        }
      }
    }
  }

  final HomeCatalogue home;

  /// Name, dosage and `perSide` by exercise id.
  final ProgrammeRuleTable catalogue;

  /// Coaching data and learn notes by exercise id.
  final ExerciseTable exercises;

  /// Whether anything the home flow shows is still placeholder content,
  /// which must not reach users (D19).
  bool get isPlaceholder =>
      home.isPlaceholder ||
      catalogue.isPlaceholder ||
      // The constructor checked that every home exercise has a coaching
      // file and a learn note, so the `!`s below cannot fail.
      home.bodyParts.any(
        (p) => p.exerciseIds.any(
          (id) =>
              exercises.exercises[id]!.learn!.status ==
              ContentStatus.placeholder,
        ),
      );
}
