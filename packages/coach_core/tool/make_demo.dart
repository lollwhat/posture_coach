// Cuts one unflagged rep of a recorded take into a stick-figure
// demonstration clip (M5, D42, D43(i)). Runs the shipped exercise definition
// over the fixture, finds rep <n>, refuses it if a form rule flagged it, and
// writes the clip from just before the rep starts to just after it ends.
//
// Run from packages/coach_core:
//   dart run tool/make_demo.dart <exercise.json> <fixture.json> <rep>
//     [left|right] [--out <clip.json>]
//
// The optional side is the near side for side-view exercises. The default
// output is ../../assets/demos/<exerciseId>.json. Which take and rep to use
// is the developer's approval (spec M5).
import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';

void main(List<String> args) {
  final outAt = args.indexOf('--out');
  final out = outAt >= 0 && outAt + 1 < args.length ? args[outAt + 1] : null;
  final positional = [
    for (final (i, a) in args.indexed)
      if (outAt < 0 || (i != outAt && i != outAt + 1)) a,
  ];
  if (positional.length < 3 ||
      positional.length > 4 ||
      int.tryParse(positional[2]) == null ||
      (outAt >= 0 && out == null)) {
    stderr.writeln(
      'Usage: dart run tool/make_demo.dart <exercise.json> <fixture.json> '
      '<rep> [left|right] [--out <clip.json>]',
    );
    exitCode = 64;
    return;
  }
  final DemonstrationClip clip;
  final ExerciseDefinition exercise;
  try {
    exercise = ExerciseDefinition.fromJson(
      jsonDecode(File(positional[0]).readAsStringSync())
          as Map<String, Object?>,
    );
    final fixtureFile = File(positional[1]);
    clip = makeDemonstration(
      exercise: exercise,
      fixture: PoseFixture.decode(fixtureFile.readAsStringSync()),
      sourceFixture: fixtureFile.uri.pathSegments.last,
      rep: int.parse(positional[2]),
      nearSide: positional.length > 3 ? Side.fromName(positional[3]) : null,
    );
  } on DemonstrationRefused catch (e) {
    stderr.writeln('make_demo: refused: ${e.message}');
    exitCode = 1;
    return;
  } on FormatException catch (e) {
    stderr.writeln('make_demo: ${e.message}');
    exitCode = 64;
    return;
  } on ArgumentError catch (e) {
    stderr.writeln('make_demo: ${e.message}: ${e.invalidValue}');
    exitCode = 64;
    return;
  } on FileSystemException catch (e) {
    stderr.writeln('make_demo: ${e.message}: ${e.path}');
    exitCode = 66;
    return;
  }
  final path = out ?? '../../assets/demos/${exercise.id}.json';
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(clip.encode());
  final ms = clip.duration.inMilliseconds;
  stdout.writeln(
    '$path: ${exercise.id} rep ${clip.sourceRep} of ${clip.sourceFixture}, '
    'no form cue; ${clip.frames.length} frames, '
    '${(ms / 1000).toStringAsFixed(2)} s',
  );
}
