// Runs an exercise's rep detection over a recorded fixture and prints the
// driver trace and each rep, with the margins the rep levels have on that
// take. Used to derive provisional rep levels from baseline fixtures.
//
// Usage:
//   dart run tool/rep_trace.dart <exercise.json> <fixture.json> [left|right]
//     [--frames]
//
// The optional side is the near side for side-view exercises.
import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';

void main(List<String> args) {
  final positional = args.where((a) => !a.startsWith('--')).toList();
  if (positional.length < 2) {
    stderr.writeln(
      'Usage: dart run tool/rep_trace.dart <exercise.json> <fixture.json> '
      '[left|right] [--frames]',
    );
    exitCode = 64;
    return;
  }
  final exercise = ExerciseDefinition.fromJson(
    jsonDecode(File(positional[0]).readAsStringSync()) as Map<String, Object?>,
  );
  final fixture = PoseFixture.decode(File(positional[1]).readAsStringSync());
  final nearSide = positional.length > 2 ? Side.fromName(positional[2]) : null;
  final session = CoachingSession(exercise: exercise, nearSide: nearSide);
  final printFrames = args.contains('--frames');

  final cycle = exercise.movement as RepCycle;
  final sign = cycle.direction == Direction.increasing ? 1 : -1;
  // Deepest value (furthest towards bottom) during each rep, and the value
  // closest to the top between reps.
  double? deepest, shallowest;
  var implausible = 0, unmeasurable = 0;
  final lines = <String>[];
  String f(double? v) => v?.toStringAsFixed(2) ?? '-';
  for (final frame in fixture.frames) {
    final r = session.addFrame(frame);
    if (!r.plausible) implausible++;
    if (r.driver == null) unmeasurable++;
    final v = r.driver;
    if (v != null) {
      if (r.phase != MovementPhase.top && r.phase != MovementPhase.waiting) {
        if (deepest == null || sign * v > sign * deepest) deepest = v;
      }
      if (r.phase == MovementPhase.top || r.completedRep != null) {
        if (shallowest == null || sign * v < sign * shallowest) {
          shallowest = v;
        }
      }
    }
    final t = (r.timestamp.inMilliseconds / 1000).toStringAsFixed(2);
    if (printFrames) {
      stdout.writeln(
        '$t ${f(v)} ${r.phase.name}${r.plausible ? '' : ' implausible'}',
      );
    }
    if (r.completedRep case final rep?) {
      lines.add(
        'rep ${rep.number} at $t s: top before ${f(shallowest)}, '
        'deepest ${f(deepest)}',
      );
      deepest = null;
      shallowest = null;
    }
  }
  stdout
    ..writeln('${exercise.id} on ${File(positional[1]).uri.pathSegments.last}')
    ..writeln(
      'levels: top ${cycle.topLevel}, bottom ${cycle.bottomLevel} '
      '(${cycle.direction.name})',
    )
    ..writeln(
      'frames: ${fixture.frames.length}, implausible or no pose: '
      '$implausible, driver not measurable: $unmeasurable',
    )
    ..writeln(lines.join('\n'))
    ..writeln(
      'reps: ${session.repCount} (script expects '
      '${fixture.labels.script.expectedRepCount})',
    );
}
