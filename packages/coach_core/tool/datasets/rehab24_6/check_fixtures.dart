// Loads every converted REHAB24-6 fixture with coach_core's fixture reader
// (sprint module D3 test). Run locally against the data folder, never in CI:
// the fixtures stay outside the repository (D50(f)).
//
// Usage (from packages/coach_core):
//   dart run tool/datasets/rehab24_6/check_fixtures.dart \
//       ~/Desktop/fyp-external-data/rehab24-6/fixtures
//
// Prints one line per file and exits 1 if any file fails to load or breaks
// the dataset conventions checked here.
import 'dart:io';

import 'package:coach_core/coach_core.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln(
      'Usage: dart run tool/datasets/rehab24_6/check_fixtures.dart <dir>',
    );
    exitCode = 64;
    return;
  }
  final files =
      Directory(args.single)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  var failed = 0;
  for (final file in files) {
    final name = file.path.substring(args.single.length);
    try {
      final f = PoseFixture.decode(file.readAsStringSync());
      final problems = datasetProblems(f);
      if (problems.isNotEmpty) throw FormatException(problems.join('; '));
      final d = f.header.dataset!;
      stdout.writeln(
        'ok $name: ${f.header.exercise} ${f.header.cameraView.name}, '
        '${d.set.jsonName}, ${f.frames.length} frames, '
        '${f.framesWithPose} with a pose, ${f.labels.reps.length} reps, '
        '${d.excludedReps.length} excluded',
      );
    } on FormatException catch (e) {
      failed++;
      stdout.writeln('FAIL $name: ${e.message}');
    }
  }
  stdout.writeln('${files.length - failed} of ${files.length} loaded');
  if (failed > 0 || files.isEmpty) exitCode = 1;
}

/// What a converted dataset fixture must hold beyond what the reader checks.
List<String> datasetProblems(PoseFixture f) {
  final d = f.header.dataset;
  if (d == null) return ['no dataset block'];
  return [
    if (f.labels.reps.isEmpty) 'no labelled reps',
    if (f.labels.script.expectedRepCount != f.labels.reps.length)
      'script has ${f.labels.script.expectedRepCount} reps, labels have '
          '${f.labels.reps.length}',
    if (!f.header.notes.contains(d.set.jsonName))
      'notes do not name the ${d.set.jsonName} set',
  ];
}
