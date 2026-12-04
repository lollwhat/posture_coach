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
//
// To find the cleanest rep (developer's definition, 4 Dec; D43(i)), rank the
// normal, unflagged reps of tuning takes by their margin from every enabled
// form rule's threshold, leaving out reps whose clip jumps faster than
// demonstrationMaxSpeed (see demonstrationCandidates):
//   dart run tool/make_demo.dart --rank <exercise.json> [left|right]
//     <tuning fixtures...>
import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';

void main(List<String> args) {
  if (args.isNotEmpty && args.first == '--rank') return _rank(args.skip(1));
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

void _rank(Iterable<String> args) {
  final rest = [...args];
  Side? nearSide;
  if (rest.length > 1 && (rest[1] == 'left' || rest[1] == 'right')) {
    nearSide = Side.fromName(rest.removeAt(1));
  }
  if (rest.length < 2) {
    stderr.writeln(
      'Usage: dart run tool/make_demo.dart --rank <exercise.json> '
      '[left|right] <tuning fixtures...>',
    );
    exitCode = 64;
    return;
  }
  final List<DemonstrationCandidate> ranked;
  try {
    final exercise = ExerciseDefinition.fromJson(
      jsonDecode(File(rest.first).readAsStringSync()) as Map<String, Object?>,
    );
    final candidates = <DemonstrationCandidate>[];
    for (final path in rest.skip(1)) {
      final file = File(path);
      final fixture = PoseFixture.decode(file.readAsStringSync());
      final found = demonstrationCandidates(
        take: file.uri.pathSegments.last,
        exercise: exercise,
        fixture: fixture,
        nearSide: nearSide,
      );
      if (found.isEmpty) {
        stdout.writeln(
          '${file.uri.pathSegments.last}: no candidate (counts differ from '
          'the script, or no normal rep stayed clear of every cue and '
          'tracking glitches)',
        );
      }
      candidates.addAll(found);
    }
    ranked = rankDemonstrationCandidates(candidates);
  } on FormatException catch (e) {
    stderr.writeln('make_demo: ${e.message}');
    exitCode = 64;
    return;
  } on ArgumentError catch (e) {
    stderr.writeln('make_demo: ${e.message}');
    exitCode = 64;
    return;
  } on FileSystemException catch (e) {
    stderr.writeln('make_demo: ${e.message}: ${e.path}');
    exitCode = 66;
    return;
  }
  stdout.writeln('margin  take  rep  fastest move (body sizes/s)  statistics');
  for (final c in ranked) {
    final stats = [
      for (final MapEntry(:key, :value) in c.statistics.entries)
        '$key ${value.toStringAsFixed(3)}',
    ].join(', ');
    stdout.writeln(
      '${c.margin.toStringAsFixed(3)}  ${c.take}  ${c.rep}  '
      '${c.speed.toStringAsFixed(2)}  $stats',
    );
  }
}
