import '../coaching/json_read.dart';
import '../content/home_content.dart';
import '../rules/content_status.dart';
import 'dose.dart';
import 'routine.dart';

/// A routine that ships with the app (RO-3), under a stable id.
final class Preset {
  Preset({required this.id, required this.routine}) {
    checkId(id, 'Preset');
  }

  /// Stable identifier, snake_case.
  final String id;

  /// The preset's name and steps; [Routine.isPreset] is true.
  final Routine routine;
}

/// The preset routines, loaded from `assets/routines/presets.json` (RE-3,
/// RO-3).
///
/// Format:
/// ```json
/// {
///   "version": "1.0.0",
///   "status": "provisional",
///   "presets": [
///     {
///       "id": "upper_back",
///       "name": "Upper back",
///       "steps": [
///         {"exercise": "wall_slide",
///          "dose": {"sets": 2, "reps": 10, "restSeconds": 30}}
///       ]
///     }
///   ]
/// }
/// ```
final class PresetCatalogue {
  /// Throws [FormatException] if [version] is empty or a preset id repeats.
  PresetCatalogue({
    required this.version,
    required this.status,
    required List<Preset> presets,
  }) : presets = List.unmodifiable(presets) {
    if (version.trim().isEmpty) {
      throw const FormatException('presets: empty version');
    }
    final ids = <String>{};
    for (final p in this.presets) {
      if (!ids.add(p.id)) {
        throw FormatException('presets: preset "${p.id}" repeats');
      }
    }
  }

  /// Throws [FormatException] if [json] is malformed, a dose is outside
  /// [DoseLimits], or a routine is invalid (name, step count).
  factory PresetCatalogue.fromJson(Map<String, Object?> json) {
    const type = 'presets';
    return PresetCatalogue(
      version: readString(json, 'version', type),
      status: ContentStatus.fromName(readString(json, 'status', type)),
      presets: [for (final p in readMaps(json, 'presets', type)) _preset(p)],
    );
  }

  /// Parses the preset file. Throws [FormatException] if malformed.
  factory PresetCatalogue.parse(String source) =>
      PresetCatalogue.fromJson(decodeJsonMap(source, 'presets'));

  final String version;

  /// The file's own status (D19).
  final ContentStatus status;

  /// In display order, including any whose exercises do not ship. Use
  /// [available] for the ones to show. Unmodifiable.
  final List<Preset> presets;

  bool get isPlaceholder => status == ContentStatus.placeholder;

  /// The presets to show, in order (RO-3): a preset is left out, not shown
  /// broken, if any of its exercises is not offered by [content] (unknown,
  /// or not on the home catalogue), or a step's dose is a hold for a rep
  /// exercise or reps for a hold.
  List<Preset> available(HomeContent content) {
    final offered = {
      for (final part in content.home.bodyParts) ...part.exerciseIds,
    };
    bool fits(RoutineStep step) {
      if (!offered.contains(step.exerciseId)) return false;
      // Never null: HomeContent checked every home exercise is in the
      // catalogue.
      final dosage = content.catalogue.exercises[step.exerciseId]!.dosage;
      return step.dose.isHold == (dosage.holdSeconds != null);
    }

    return [
      for (final p in presets)
        if (p.routine.steps.every(fits)) p,
    ];
  }
}

Preset _preset(Map<String, Object?> json) {
  const type = 'Preset';
  final id = readString(json, 'id', type);
  final name = readText(json, 'name', type);
  final steps = [
    for (final s in readMaps(json, 'steps', type))
      RoutineStep(
        exerciseId: readText(s, 'exercise', 'Preset step'),
        dose: Dose.fromJson(readMap(s, 'dose', 'Preset step')),
      ),
  ];
  final Routine routine;
  try {
    routine = Routine(name: name, isPreset: true, steps: steps);
  } on ArgumentError catch (e) {
    throw FormatException('$type "$id": ${e.message} (${e.name ?? ''})');
  }
  return Preset(id: id, routine: routine);
}
