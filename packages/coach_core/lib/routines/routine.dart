import '../content/exercise_catalogue.dart';
import '../fixtures/recording_script.dart' show CameraView;
import 'dose.dart';

/// One exercise in a routine, with the dose the user set for it (D52).
final class RoutineStep {
  /// Throws [ArgumentError] if [exerciseId] is empty.
  RoutineStep({required this.exerciseId, required this.dose}) {
    if (exerciseId.isEmpty) {
      throw ArgumentError.value(exerciseId, 'exerciseId', 'must not be empty');
    }
  }

  final String exerciseId;
  final Dose dose;

  @override
  bool operator ==(Object other) =>
      other is RoutineStep &&
      other.exerciseId == exerciseId &&
      other.dose == dose;

  @override
  int get hashCode => Object.hash(exerciseId, dose);

  @override
  String toString() => 'RoutineStep($exerciseId, $dose)';
}

/// An ordered list of exercises, each with its dose (D51, RO-2). A single
/// exercise is a one-step routine ([Routine.single]).
final class Routine {
  static const maxNameLength = 40;
  static const minSteps = 1;
  static const maxSteps = 12;

  /// [name] is trimmed. The same exercise may appear more than once.
  ///
  /// Throws [ArgumentError] if [id] is negative, the trimmed name is empty
  /// or longer than [maxNameLength] characters, or there are fewer than
  /// [minSteps] or more than [maxSteps] steps.
  Routine({
    this.id = 0,
    required String name,
    this.isPreset = false,
    required List<RoutineStep> steps,
  }) : name = name.trim(),
       steps = List.unmodifiable(steps) {
    if (id < 0) throw ArgumentError.value(id, 'id', 'must not be negative');
    final length = this.name.runes.length;
    if (length == 0 || length > maxNameLength) {
      throw ArgumentError.value(
        name,
        'name',
        'must be 1 to $maxNameLength characters',
      );
    }
    if (this.steps.length < minSteps || this.steps.length > maxSteps) {
      throw ArgumentError.value(
        steps.length,
        'steps',
        'must have $minSteps to $maxSteps steps',
      );
    }
  }

  /// The one-step routine that runs [exercise] on its own at [dose] (D51,
  /// RO-1), named after the exercise.
  factory Routine.single(CatalogueExercise exercise, Dose dose) => Routine(
    name: exercise.name,
    steps: [RoutineStep(exerciseId: exercise.id, dose: dose)],
  );

  /// The storage id, or 0 until stored (and for presets).
  final int id;

  /// Trimmed, 1 to [maxNameLength] characters.
  final String name;

  /// Whether this routine ships with the app (RO-3).
  final bool isPreset;

  /// In run order. Unmodifiable.
  final List<RoutineStep> steps;

  /// This routine with the given values changed. Throws [ArgumentError] as
  /// the constructor does.
  Routine copyWith({int? id, String? name, List<RoutineStep>? steps}) =>
      Routine(
        id: id ?? this.id,
        name: name ?? this.name,
        isPreset: isPreset,
        steps: steps ?? this.steps,
      );

  @override
  String toString() =>
      'Routine($id, "$name"${isPreset ? ', preset' : ''}, $steps)';
}

/// The indexes of [routine]'s steps whose camera view ([viewOf] the step's
/// exercise id) differs from the step before. The first step is never
/// included: it has no step before it.
///
/// The builder shows a "Then turn" divider before each, and the runner a
/// turn card.
List<int> viewChanges(
  Routine routine,
  CameraView Function(String exerciseId) viewOf,
) => stepViewChanges(routine.steps, viewOf);

/// [viewChanges] for a list of steps, such as a routine still being built
/// (`RoutineDraft`), which may have none.
List<int> stepViewChanges(
  List<RoutineStep> steps,
  CameraView Function(String exerciseId) viewOf,
) {
  final views = [for (final s in steps) viewOf(s.exerciseId)];
  return [
    for (var i = 1; i < views.length; i++)
      if (views[i] != views[i - 1]) i,
  ];
}
