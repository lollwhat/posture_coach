import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';

/// The shipped exercise data at the app root (RE-3).
const assetDir = '../../assets/exercises';

Future<ExerciseTable> loadShipped() => ExerciseTable.load(
  File('$assetDir/rule_table.json').readAsStringSync(),
  (name) async => File('$assetDir/$name').readAsString(),
);

/// The shipped split squat with no leading foot in its setup, so
/// [CoachingSession] does not repair leg label swaps (M14). Only for tests
/// that need a recorded swap glitch as it came from ML Kit (the demonstration
/// tracking check); nothing in the app runs it.
ExerciseDefinition unrepairedSplitSquat() {
  final json =
      jsonDecode(File('$assetDir/split_squat.json').readAsStringSync())
          as Map<String, Object?>;
  final setup = Map<String, Object?>.of(json['setup']! as Map<String, Object?>)
    ..remove('leadingFoot');
  final exercise = ExerciseDefinition.fromJson({...json, 'setup': setup});
  assert(exercise.setup.leadingFoot == null);
  return exercise;
}
