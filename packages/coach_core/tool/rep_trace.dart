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
  final json =
      jsonDecode(File(positional[0]).readAsStringSync())
          as Map<String, Object?>;
  final exercise = ExerciseDefinition.fromJson(json);
  // The same exercise with the levels only, no minimum excursion, to list
  // every cycle through both levels and how far it moved each way.
  final levelsOnly = ExerciseDefinition.fromJson({
    ...json,
    'movement': {...(json['movement']! as Map<String, Object?>)}
      ..remove('minExcursion'),
  });
  final fixture = PoseFixture.decode(File(positional[1]).readAsStringSync());
  final nearSide = positional.length > 2 ? Side.fromName(positional[2]) : null;
  final session = CoachingSession(exercise: exercise, nearSide: nearSide);
  final cycles = CoachingSession(exercise: levelsOnly, nearSide: nearSide);
  final printFrames = args.contains('--frames');

  final cycle = exercise.movement as RepCycle;
  final sign = cycle.direction == Direction.increasing ? 1 : -1;
  // Deepest value (furthest towards bottom) during each rep, and the value
  // closest to the top between reps.
  double? deepest, shallowest;
  // Each cycle through both levels, as RepCycle.minExcursion measures it:
  // down from the peak of the top phase it left to its deepest value, up
  // from there to the peak of the top phase that follows.
  final legs = <({String at, double down, double deepest, double? up})>[];
  double? topPeak, leftPeak, cycleDeepest, upPeak;
  var previous = MovementPhase.waiting;
  var implausible = 0, unmeasurable = 0;
  final lines = <String>[];
  String f(double? v) => v?.toStringAsFixed(2) ?? '-';
  for (final frame in fixture.frames) {
    final r = session.addFrame(frame);
    final c = cycles.addFrame(frame);
    if (c.driver case final v?) {
      final towardsStart = sign * v < sign * (topPeak ?? v);
      if (c.phase == MovementPhase.top) {
        if (c.completedRep != null) {
          if (legs.isNotEmpty && legs.last.up == null) {
            legs.last = (
              at: legs.last.at,
              down: legs.last.down,
              deepest: legs.last.deepest,
              up: (upPeak! - legs.last.deepest).abs(),
            );
          }
          legs.add((
            at: (c.timestamp.inMilliseconds / 1000).toStringAsFixed(2),
            down: (leftPeak! - cycleDeepest!).abs(),
            deepest: cycleDeepest,
            up: null,
          ));
          topPeak = upPeak = v;
        } else if (previous != MovementPhase.top) {
          topPeak = v;
        } else if (towardsStart) {
          topPeak = v;
        }
        if (legs.isNotEmpty && legs.last.up == null) {
          if (sign * v < sign * upPeak!) upPeak = v;
        }
      } else {
        if (previous == MovementPhase.top) {
          leftPeak = topPeak;
          cycleDeepest = v;
          if (legs.isNotEmpty && legs.last.up == null) {
            legs.last = (
              at: legs.last.at,
              down: legs.last.down,
              deepest: legs.last.deepest,
              up: (upPeak! - legs.last.deepest).abs(),
            );
          }
        } else if (previous != MovementPhase.waiting &&
            sign * v > sign * cycleDeepest!) {
          cycleDeepest = v;
        }
      }
      previous = c.phase;
    }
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
  if (legs.isNotEmpty && legs.last.up == null) {
    legs.last = (
      at: legs.last.at,
      down: legs.last.down,
      deepest: legs.last.deepest,
      up: (upPeak! - legs.last.deepest).abs(),
    );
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
      'cycles through both levels (levels only, no minimum excursion), '
      'moved down / up:',
    )
    ..writeln(
      [
        for (final (i, l) in legs.indexed)
          '  ${i + 1} at ${l.at} s: ${f(l.down)} / '
              '${l.up == null ? f(null) : f(l.up)}',
      ].join('\n'),
    )
    ..writeln(
      'reps: ${session.repCount} (script expects '
      '${fixture.labels.script.expectedRepCount})',
    );
}
