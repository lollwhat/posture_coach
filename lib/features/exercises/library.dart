import 'package:coach_core/coach_core.dart';

/// One exercise of the library (D51): an exercise on a home-catalogue body
/// part, with its catalogue entry (name, default dose) and coaching data
/// (camera view, setup, learn note). [HomeContent] guarantees both for
/// every exercise it lists.
typedef LibraryExercise = ({
  CatalogueExercise catalogue,
  ExerciseDefinition exercise,
  List<BodyPart> bodyParts,
});

/// Every library exercise once, in the home catalogue's order (body parts
/// in order, then exercises in each), with every body part it is listed
/// under.
List<LibraryExercise> libraryExercises(HomeContent content) {
  final order = <String>[];
  final parts = <String, List<BodyPart>>{};
  for (final part in content.home.bodyParts) {
    for (final id in part.exerciseIds) {
      if (!parts.containsKey(id)) order.add(id);
      (parts[id] ??= []).add(part);
    }
  }
  return [
    for (final id in order)
      (
        catalogue: content.catalogue.exercises[id]!,
        exercise: content.exercises.exercises[id]!,
        bodyParts: parts[id]!,
      ),
  ];
}

/// [exerciseId]'s library entry in [content], or null if it is not in the
/// library.
LibraryExercise? libraryExercise(HomeContent content, String exerciseId) {
  for (final e in libraryExercises(content)) {
    if (e.catalogue.id == exerciseId) return e;
  }
  return null;
}
