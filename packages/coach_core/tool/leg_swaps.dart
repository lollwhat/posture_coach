// Finds frames where ML Kit seems to have swapped the left and right leg
// labels in a side-view take, and shows what that does to rep counting and
// the per-rep rule statistic. Used for
// docs/evaluation/split-squat-leg-swaps.md (M5 close-out, 4 Dec 2026).
//
// Since M14 (7 Dec 2026) CoachingSession runs the stance repair itself
// (repairLegSwap), so every copy below is repaired again inside the session:
// "original" now gives the "stance" figures, and the other copies are those
// repairs with the stance repair on top. The note's "original" column, and
// the other copies as published, come from the tag split-squat-pre-repair
// (the last main commit without the repair); check it out to reproduce
// them. _stanceSwaps below is the prototype of repairLegSwap.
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
// Each take is run as recorded and in five repaired copies:
//   fixed:  in each swapped frame, hip, knee, ankle, heel and foot index are
//           swapped back, left for right;
//   lower:  the same without the hips (knee, ankle, heel, foot index only);
//   dropped: each swapped frame is replaced by a frame with no landmarks;
//   previous: a repair that could run live, frame by frame, without the
//           take's majority (which needs the whole take). Each frame's knees
//           and ankles are compared with the last repaired positions of
//           each joint; if they sit closer with left and right exchanged,
//           the frame's legs (hips included) are swapped. A real leg cannot
//           cross the body in one frame, but a label swap jumps it there.
//           The first frame is taken as it is.
//   stance: a repair that could run live from each frame alone. The toes
//           show which way the person faces (heel to toe, both feet), and in
//           this stance the near-side foot is the front one (D15), so a frame
//           whose near-side ankle is behind the far-side ankle has its legs
//           (hips included) swapped.
// For "previous" and "stance" it also prints how their swaps line up with the majority
// detector's: frames both swap, frames only the detector flags (missed) and
// frames only the repair swaps (extra).
// For each copy it prints the rep count, each rep's completion time and
// flags, the rule's per-rep statistic (ruleStatistics), and the lowest
// standing peak: the highest driver value at the top between two counted
// reps, lowest over the gaps (what the top rep level is set against).
//
// Run from packages/coach_core:
//   dart run tool/leg_swaps.dart <exercise.json> <left|right> <rule id>
//     [--min-gap <body sizes>] [--write <dir>] <fixture.json...>
//
// --write saves the fixed, previous and stance copies as fixtures in <dir>, named
// <copy>_<fixture>, for tool/rep_trace.dart.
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
  // Options with a value: --min-gap and --write.
  final options = <String, String?>{};
  final positional = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--min-gap' || args[i] == '--write') {
      options[args[i]] = i + 1 < args.length ? args[++i] : null;
    } else {
      positional.add(args[i]);
    }
  }
  final minGap = options.containsKey('--min-gap')
      ? double.tryParse(options['--min-gap'] ?? '')
      : 0.0;
  final writeTo = options['--write'];
  if (positional.length < 4 ||
      minGap == null ||
      minGap < 0 ||
      (options.containsKey('--write') && writeTo == null)) {
    stderr.writeln(
      'Usage: dart run tool/leg_swaps.dart <exercise.json> <left|right> '
      '<rule id> [--min-gap <body sizes>] [--write <dir>] <fixture.json...>',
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
      writeTo: writeTo,
    );
  }
}

/// The "stance" repair: for each frame, whether it swaps the legs, from that
/// frame alone. The way the person faces is where the toes point from the
/// heels (both feet together, so it does not depend on the labels). In this
/// stance the near-side foot is the front one (D15), so a frame whose
/// near-side ankle is behind the far-side ankle along that direction has its
/// legs swapped. `false` when the feet or ankles are not measurable.
List<bool> _stanceSwaps(
  PoseFixture fixture,
  MeasureContext context,
  Side nearSide,
) {
  final (nearAnkle, farAnkle) = nearSide == Side.left
      ? (Joint.leftAnkle, Joint.rightAnkle)
      : (Joint.rightAnkle, Joint.leftAnkle);
  return [
    for (final f in fixture.frames)
      () {
        Landmark? p(Joint j) =>
            f.landmark(j, minLikelihood: context.minLikelihood);
        var facing = 0.0;
        for (final (toe, heel) in [
          (Joint.leftFootIndex, Joint.leftHeel),
          (Joint.rightFootIndex, Joint.rightHeel),
        ]) {
          final t = p(toe), h = p(heel);
          if (t != null && h != null) facing += t.x - h.x;
        }
        final near = p(nearAnkle), far = p(farAnkle);
        if (facing == 0 || near == null || far == null) return false;
        return (near.x - far.x) * facing.sign < 0;
      }(),
  ];
}

/// The "previous" repair: for each frame, whether it swaps the legs, worked
/// out from earlier frames only.
List<bool> _previousFrameSwaps(PoseFixture fixture, MeasureContext context) {
  const pairs = [
    (Joint.leftKnee, Joint.rightKnee),
    (Joint.leftAnkle, Joint.rightAnkle),
  ];
  final last = <Joint, Landmark>{};
  double dist(Landmark a, Landmark b) =>
      math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));
  final swaps = <bool>[];
  for (final f in fixture.frames) {
    var same = 0.0, crossed = 0.0, compared = 0;
    for (final (l, r) in pairs) {
      final a = f.landmark(l, minLikelihood: context.minLikelihood);
      final b = f.landmark(r, minLikelihood: context.minLikelihood);
      final pa = last[l], pb = last[r];
      if (a == null || b == null || pa == null || pb == null) continue;
      same += dist(a, pa) + dist(b, pb);
      crossed += dist(a, pb) + dist(b, pa);
      compared++;
    }
    final swap = compared > 0 && crossed < same;
    swaps.add(swap);
    for (final (l, r) in pairs) {
      final a = f.landmark(l, minLikelihood: context.minLikelihood);
      final b = f.landmark(r, minLikelihood: context.minLikelihood);
      if (a != null) last[swap ? r : l] = a;
      if (b != null) last[swap ? l : r] = b;
    }
  }
  return swaps;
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
  required String? writeTo,
}) {
  final flips = _detect(fixture, context, minGap);
  final previous = _previousFrameSwaps(fixture, context);
  final stance = _stanceSwaps(fixture, context, nearSide);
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
    'previous': _withFrames(fixture, [
      for (final (i, f) in fixture.frames.indexed)
        previous[i] ? _swapLegs(f, hips: true) : f,
    ]),
    'stance': _withFrames(fixture, [
      for (final (i, f) in fixture.frames.indexed)
        stance[i] ? _swapLegs(f, hips: true) : f,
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
  for (final (label, swaps) in [('previous', previous), ('stance', stance)]) {
    var both = 0, missed = 0, extra = 0;
    for (var i = 0; i < flips.length; i++) {
      final h = flips[i] != null, p = swaps[i];
      if (h && p) both++;
      if (h && !p) missed++;
      if (!h && p) extra++;
    }
    stdout.writeln(
      '  $label repair: swaps ${both + extra}; with the detector '
      '$both, missed $missed, extra $extra',
    );
  }
  if (writeTo != null) {
    for (final label in ['fixed', 'previous', 'stance']) {
      File('$writeTo/${label}_$name')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(copies[label]!.encode());
    }
  }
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
