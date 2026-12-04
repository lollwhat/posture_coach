// Finds frames where ML Kit seems to have swapped the left and right leg
// labels in a side-view take, and shows what that does to rep counting and
// the per-rep rule statistic. Used for
// docs/evaluation/split-squat-leg-swaps.md (M5 close-out, 4 Dec 2026).
//
// A frame is "swapped" when the left and right ankles, or the left and right
// knees, are in the opposite left-to-right image order from the take's
// majority (both landmarks at the session's minimum likelihood). In a split
// stance held for the whole take that order should not change. With
// --min-gap g, a pair only counts (for the majority and for a flip) when the
// two landmarks are at least g body sizes apart horizontally (body size: the
// near-side shoulder to hip distance of the raw frame, as in
// MeasureContext.bodySize), so jitter of nearly level joints is not read as a
// swap.
//
// Each take is run as recorded and in three repaired copies:
//   fixed:  in each swapped frame, hip, knee, ankle, heel and foot index are
//           swapped back, left for right;
//   lower:  the same without the hips (knee, ankle, heel, foot index only);
//   dropped: each swapped frame is replaced by a frame with no landmarks.
// For each copy it prints the rep count, each rep's completion time and
// flags, the rule's per-rep statistic (ruleStatistics), and the lowest
// standing peak: the highest driver value at the top between two counted
// reps, lowest over the gaps (what the top rep level is set against).
//
// Run from packages/coach_core:
//   dart run tool/leg_swaps.dart <exercise.json> <left|right> <rule id>
//     [--min-gap <body sizes>] <fixture.json...>
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';

const _legJoints = [
  (Joint.leftHip, Joint.rightHip),
  (Joint.leftKnee, Joint.rightKnee),
  (Joint.leftAnkle, Joint.rightAnkle),
  (Joint.leftHeel, Joint.rightHeel),
  (Joint.leftFootIndex, Joint.rightFootIndex),
];

void main(List<String> args) {
  final gapAt = args.indexOf('--min-gap');
  final minGap = gapAt < 0
      ? 0.0
      : gapAt + 1 < args.length
      ? double.tryParse(args[gapAt + 1])
      : null;
  final positional = [
    for (final (i, a) in args.indexed)
      if (gapAt < 0 || (i != gapAt && i != gapAt + 1)) a,
  ];
  if (positional.length < 4 || minGap == null || minGap < 0) {
    stderr.writeln(
      'Usage: dart run tool/leg_swaps.dart <exercise.json> <left|right> '
      '<rule id> [--min-gap <body sizes>] <fixture.json...>',
    );
    exitCode = 64;
    return;
  }
  final exercise = ExerciseDefinition.fromJson(
    jsonDecode(File(positional[0]).readAsStringSync()) as Map<String, Object?>,
  );
  final nearSide = Side.fromName(positional[1]);
  final rule = exercise.rules.firstWhere(
    (r) => r.id == positional[2],
    orElse: () => throw ArgumentError.value(positional[2], 'rule id'),
  );
  final context = CoachingSession(
    exercise: exercise,
    nearSide: nearSide,
  ).context;
  stdout.writeln(
    '${exercise.id}, near side ${nearSide.name}, rule ${rule.id}, '
    'min gap ${minGap.toStringAsFixed(2)} body sizes',
  );
  for (final path in positional.skip(3)) {
    final fixture = PoseFixture.decode(File(path).readAsStringSync());
    _take(
      name: File(path).uri.pathSegments.last,
      fixture: fixture,
      exercise: exercise,
      nearSide: nearSide,
      rule: rule,
      context: context,
      minGap: minGap,
    );
  }
}

enum _Flip { ankles, knees, both }

/// The left-to-right order of one pair: 1 if left is to the right of right
/// in the image, -1 if the other way, `null` if not measurable or closer
/// than the minimum gap.
int? _order(
  PoseFrame f,
  Joint l,
  Joint r,
  MeasureContext context,
  double minGap,
) {
  final a = f.landmark(l, minLikelihood: context.minLikelihood);
  final b = f.landmark(r, minLikelihood: context.minLikelihood);
  if (a == null || b == null) return null;
  final dx = a.x - b.x;
  if (minGap > 0) {
    final size = context.bodySize(f);
    if (size == null || dx.abs() < minGap * size) return null;
  }
  return dx == 0 ? null : dx.sign.toInt();
}

List<_Flip?> _detect(
  PoseFixture fixture,
  MeasureContext context,
  double minGap,
) {
  final ankles = [
    for (final f in fixture.frames)
      _order(f, Joint.leftAnkle, Joint.rightAnkle, context, minGap),
  ];
  final knees = [
    for (final f in fixture.frames)
      _order(f, Joint.leftKnee, Joint.rightKnee, context, minGap),
  ];
  int majority(List<int?> o) =>
      o.whereType<int>().fold(0, (s, v) => s + v) >= 0 ? 1 : -1;
  final ma = majority(ankles), mk = majority(knees);
  return [
    for (var i = 0; i < fixture.frames.length; i++)
      switch ((ankles[i] == -ma, knees[i] == -mk)) {
        (true, true) => _Flip.both,
        (true, false) => _Flip.ankles,
        (false, true) => _Flip.knees,
        _ => null,
      },
  ];
}

PoseFrame _swapLegs(PoseFrame f, {required bool hips}) {
  final m = Map.of(f.landmarks);
  for (final (l, r) in _legJoints) {
    if (!hips && l == Joint.leftHip) continue;
    final a = f.landmarks[l], b = f.landmarks[r];
    m.remove(l);
    m.remove(r);
    if (b != null) m[l] = b;
    if (a != null) m[r] = a;
  }
  return PoseFrame(
    timestamp: f.timestamp,
    imageWidth: f.imageWidth,
    imageHeight: f.imageHeight,
    landmarks: m,
  );
}

PoseFixture _withFrames(PoseFixture fixture, List<PoseFrame> frames) =>
    PoseFixture.fromJson({
      ...fixture.toJson(),
      'frames': [for (final f in frames) f.toJson()],
    });

void _take({
  required String name,
  required PoseFixture fixture,
  required ExerciseDefinition exercise,
  required Side nearSide,
  required FormRule rule,
  required MeasureContext context,
  required double minGap,
}) {
  final flips = _detect(fixture, context, minGap);
  final swapped = flips.where((f) => f != null).length;
  final kinds = {
    for (final k in _Flip.values) k: flips.where((f) => f == k).length,
  };

  // Where the swapped frames fall in the recorded take.
  final probe = CoachingSession(exercise: exercise, nearSide: nearSide);
  var plausible = 0, inRep = 0;
  for (final (i, f) in fixture.frames.indexed) {
    final r = probe.addFrame(f);
    if (flips[i] == null) continue;
    if (r.plausible) {
      plausible++;
      if (r.phase != MovementPhase.top && r.phase != MovementPhase.waiting) {
        inRep++;
      }
    }
  }
  final end = fixture.frames.last.timestamp - fixture.frames.first.timestamp;
  stdout
    ..writeln()
    ..writeln(
      '$name: ${fixture.header.notes.split('.').first}; '
      '${(end.inMilliseconds / 1000).toStringAsFixed(2)} s',
    )
    ..writeln(
      '  swapped $swapped of ${fixture.frames.length} '
      '(ankles only ${kinds[_Flip.ankles]}, knees only ${kinds[_Flip.knees]}, '
      'both ${kinds[_Flip.both]}); plausible $plausible, in a rep $inRep',
    );

  final copies = {
    'original': fixture,
    'fixed': _withFrames(fixture, [
      for (final (i, f) in fixture.frames.indexed)
        flips[i] == null ? f : _swapLegs(f, hips: true),
    ]),
    'lower': _withFrames(fixture, [
      for (final (i, f) in fixture.frames.indexed)
        flips[i] == null ? f : _swapLegs(f, hips: false),
    ]),
    'dropped': _withFrames(fixture, [
      for (final (i, f) in fixture.frames.indexed)
        flips[i] == null
            ? f
            : PoseFrame(
                timestamp: f.timestamp,
                imageWidth: f.imageWidth,
                imageHeight: f.imageHeight,
                landmarks: const {},
              ),
    ]),
  };
  String d(double? v) => v?.toStringAsFixed(1) ?? '-';
  final t0 = fixture.frames.first.timestamp;
  String s(Duration t) => ((t - t0).inMilliseconds / 1000).toStringAsFixed(2);
  for (final MapEntry(key: label, value: copy) in copies.entries) {
    final session = CoachingSession(exercise: exercise, nearSide: nearSide);
    // Top-phase stretches: the rep count when each started, its lowest and
    // highest driver value.
    final stretches = <({int after, double low, double high})>[];
    double? low, high;
    var after = 0;
    var wasTop = false;
    for (final f in copy.frames) {
      final r = session.addFrame(f);
      final top = r.phase == MovementPhase.top;
      if (top && !wasTop) {
        after = r.repCount;
        low = high = null;
      }
      if (top && r.driver != null) {
        low = math.min(low ?? r.driver!, r.driver!);
        high = math.max(high ?? r.driver!, r.driver!);
      }
      if (!top && wasTop && low != null) {
        stretches.add((after: after, low: low, high: high!));
      }
      wasTop = top;
    }
    final count = session.repCount;
    // The highest value reached at the top between rep k and rep k + 1
    // (over every top stretch in that gap), then the lowest of those: how
    // close standing came to the top level.
    final peaks = <int, double>{};
    for (final x in stretches) {
      if (x.after < 1 || x.after >= count) continue;
      peaks[x.after] = math.max(peaks[x.after] ?? x.high, x.high);
    }
    final standLow = peaks.isEmpty ? null : peaks.values.reduce(math.min);
    final standLowAfter = standLow == null
        ? null
        : peaks.entries.firstWhere((e) => e.value == standLow).key;
    final stats = ruleStatistics(
      exercise: exercise,
      rule: rule,
      fixture: copy,
      nearSide: nearSide,
    );
    final reps = session.reps;
    stdout
      ..writeln(
        '  $label: ${reps.length} reps (script '
        '${fixture.labels.script.expectedRepCount}); flagged '
        '${[for (final r in reps)
          if (r.flaggedRules.contains(rule.id)) r.number].join(',')}; lowest standing peak between reps ${d(standLow)}'
        '${standLowAfter == null ? '' : ' (after rep $standLowAfter)'}',
      )
      ..writeln(
        '    ${[for (final (i, r) in reps.indexed) '${r.number}@${s(r.completedAt)}s:'
              '${d(i < stats.length ? stats[i] : null)}'].join(' ')}',
      );
  }
}
