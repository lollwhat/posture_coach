import 'dart:io';

import 'package:coach_core/coach_core.dart';

/// The shipped exercise data at the app root (RE-3).
const assetDir = '../../assets/exercises';

Future<ExerciseTable> loadShipped() => ExerciseTable.load(
  File('$assetDir/rule_table.json').readAsStringSync(),
  (name) async => File('$assetDir/$name').readAsString(),
);
