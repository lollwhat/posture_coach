import 'dart:math' as math;

import '../coaching/coaching_session.dart';
import '../coaching/exercise.dart';
import '../coaching/measurement.dart';
import '../coaching/plausibility.dart';
import '../fixtures/dataset_source.dart';
import '../fixtures/pose_fixture.dart';
import '../pose/joint.dart';
import '../pose/landmark_smoother.dart';
import '../pose/pose_frame.dart';
import 'rep_matching.dart';
import 'statistics.dart';

// Domain-gap measures between the REHAB24-6 dataset and the app's setting
// (sprint module D6, D50; how the gate is measured is pre-registered in
// `docs/evaluation/rehab24-6-plan.md`, sections 5 and 8). Offline evaluation
// only, never used by the app. Module D8 reuses [pairMeasurement].

/// Whether [t] lies inside one of [reps], ends included.
bool insideReps(Duration t, Iterable<LabelledRep> reps) =>
    reps.any((r) => r.start <= t && t <= r.end);

/// The same measurement from two landmark sources on the same frames:
/// [estimate] (e.g. MediaPipe) against [reference] (e.g. mocap joints).
final class PairedMeasure {
  PairedMeasure(List<double> estimate, List<double> reference)
    : estimate = List.unmodifiable(estimate),
      reference = List.unmodifiable(reference) {
    if (estimate.length != reference.length) {
      throw ArgumentError(
        '${estimate.length} estimate values but ${reference.length} '
        'reference values',
      );
    }
  }

  /// Pools several recordings' pairs.
  factory PairedMeasure.pooled(Iterable<PairedMeasure> parts) => PairedMeasure(
    [for (final p in parts) ...p.estimate],
    [for (final p in parts) ...p.reference],
  );

  final List<double> estimate;
  final List<double> reference;

  int get n => estimate.length;

  /// Estimate minus reference, per frame.
  List<double> get differences => [
    for (var i = 0; i < n; i++) estimate[i] - reference[i],
  ];

  List<double> get absoluteDifferences => [
    for (final d in differences) d.abs(),
  ];

  /// The gate's statistic (pre-registration section 5, criterion 1);
  /// `null` with no pairs.
  double? get medianAbsoluteDifference => median(absoluteDifferences);

  /// Median of estimate minus reference: positive when the estimate reads
  /// higher. `null` with no pairs.
  double? get medianDifference => median(differences);

  /// 90th percentile of the absolute differences; `null` with no pairs.
  double? get p90AbsoluteDifference => quantile(absoluteDifferences, 0.9);
}

/// Pairs [measurement] between frames of [estimate] and [reference] that
/// have the same timestamp (both on the video's frame clock, as the module
/// D3 converter writes them). A frame counts only if [include] accepts its
/// timestamp and the measurement is measurable in both sources.
///
/// Frames are used raw, without the app's smoothing: the gate compares the
/// pose estimate itself with the reference.
PairedMeasure pairMeasurement({
  required List<PoseFrame> estimate,
  required List<PoseFrame> reference,
  required Measurement measurement,
  required MeasureContext context,
  bool Function(Duration timestamp)? include,
}) {
  final byTime = {for (final f in reference) f.timestamp: f};
  final e = <double>[], r = <double>[];
  for (final f in estimate) {
    if (include != null && !include(f.timestamp)) continue;
    final ref = byTime[f.timestamp];
    if (ref == null) continue;
    final a = measurement.measure(f, context);
    final b = measurement.measure(ref, context);
    if (a == null || b == null) continue;
    e.add(a);
    r.add(b);
  }
  return PairedMeasure(e, r);
}

/// How many frames lack a landmark an exercise needs (pre-registration
/// section 5, criterion 2).
final class LikelihoodShare {
  LikelihoodShare({
    required this.frames,
    required this.below,
    required Map<Joint, int> belowByJoint,
  }) : belowByJoint = Map.unmodifiable(belowByJoint) {
    if (below < 0 || below > frames) {
      throw ArgumentError('below ($below) must be in 0..frames ($frames)');
    }
  }

  factory LikelihoodShare.pooled(Iterable<LikelihoodShare> parts) {
    final byJoint = <Joint, int>{};
    var frames = 0, below = 0;
    for (final p in parts) {
      frames += p.frames;
      below += p.below;
      for (final MapEntry(:key, :value) in p.belowByJoint.entries) {
        byJoint[key] = (byJoint[key] ?? 0) + value;
      }
    }
    return LikelihoodShare(frames: frames, below: below, belowByJoint: byJoint);
  }

  /// Frames looked at.
  final int frames;

  /// Frames where at least one needed landmark is missing or below the
  /// likelihood threshold.
  final int below;

  /// Per needed joint, the frames where that joint is missing or below.
  final Map<Joint, int> belowByJoint;

  /// [below] / [frames]; `null` with no frames.
  double? get share => frames == 0 ? null : below / frames;
}

/// Counts the frames of [frames] (all of them unless [include] says
/// otherwise) where any of [needed] is missing or below [minLikelihood],
/// the app's threshold. A frame with no pose counts as below.
LikelihoodShare lowLikelihoodShare(
  List<PoseFrame> frames,
  Set<Joint> needed, {
  double minLikelihood = PoseFrame.defaultMinLikelihood,
  bool Function(Duration timestamp)? include,
}) {
  if (needed.isEmpty) throw ArgumentError('No needed joints');
  final byJoint = {for (final j in needed) j: 0};
  var n = 0, below = 0;
  for (final f in frames) {
    if (include != null && !include(f.timestamp)) continue;
    n++;
    var any = false;
    for (final j in needed) {
      if (f.landmark(j, minLikelihood: minLikelihood) == null) {
        byJoint[j] = byJoint[j]! + 1;
        any = true;
      }
    }
    if (any) below++;
  }
  return LikelihoodShare(frames: n, below: below, belowByJoint: byJoint);
}

/// What the side-view plausibility check ([nearSideFromDepth]) says about
/// frames whose near side is known from elsewhere.
final class DepthCheckCounts {
  const DepthCheckCounts({
    required this.agree,
    required this.opposite,
    required this.unknown,
  });

  factory DepthCheckCounts.pooled(Iterable<DepthCheckCounts> parts) =>
      DepthCheckCounts(
        agree: parts.fold(0, (s, p) => s + p.agree),
        opposite: parts.fold(0, (s, p) => s + p.opposite),
        unknown: parts.fold(0, (s, p) => s + p.unknown),
      );

  /// Depth gives the known near side: the check passes.
  final int agree;

  /// Depth gives the other side: the check fails (as on a label swap).
  final int opposite;

  /// A shoulder or hip is not measurable, z is not finite, or both sides
  /// are at the same depth: the check fails.
  final int unknown;

  int get frames => agree + opposite + unknown;
}

/// Runs the side-view plausibility check on [frames] against the known
/// [nearSide]. Frames are used raw, as [CoachingSession] checks them before
/// smoothing.
DepthCheckCounts sideViewDepthCheck(
  List<PoseFrame> frames,
  Side nearSide, {
  double minLikelihood = PoseFrame.defaultMinLikelihood,
  bool Function(Duration timestamp)? include,
}) {
  var agree = 0, opposite = 0, unknown = 0;
  for (final f in frames) {
    if (include != null && !include(f.timestamp)) continue;
    switch (nearSideFromDepth(f, minLikelihood: minLikelihood)) {
      case null:
        unknown++;
      case final s when s == nearSide:
        agree++;
      case _:
        opposite++;
    }
  }
  return DepthCheckCounts(agree: agree, opposite: opposite, unknown: unknown);
}

/// [frames] smoothed as the app smooths them ([LandmarkSmoother] with its
/// default time constant), for comparing per-rep values with the
/// developer's takes, which were measured the same way.
List<PoseFrame> smoothAsApp(List<PoseFrame> frames) {
  final s = LandmarkSmoother();
  return [for (final f in frames) s.smooth(f)];
}

/// A rep's span for [repExtremes].
typedef RepWindow = ({Duration start, Duration end});

/// The lowest and highest value of a measurement around one rep.
typedef RepExtreme = ({double? min, double? max});

/// For each rep in [windows] (in time order), the lowest and highest
/// value of [measurement] from [lookback] before the rep's start (but not
/// before the previous rep's end) to its end. The look-back takes in the
/// standing or start position before a rep, which the app's own rep span
/// starts after (it starts when the driver leaves the top level), so the
/// dataset's labelled reps and the app's reps are read alike. `null` when
/// no frame in the span is measurable.
///
/// [lookback] is a tool setting for finding the position before a rep, not
/// a form threshold.
List<RepExtreme> repExtremes({
  required List<PoseFrame> frames,
  required Measurement measurement,
  required MeasureContext context,
  required List<RepWindow> windows,
  Duration lookback = const Duration(seconds: 2),
}) {
  final out = <RepExtreme>[];
  Duration? previousEnd;
  for (final w in windows) {
    if (w.end < w.start) throw ArgumentError('Rep window ends before start');
    if (previousEnd != null && w.start < previousEnd) {
      throw ArgumentError('Rep windows must be in time order, not overlap');
    }
    var from = w.start - lookback;
    if (previousEnd != null && from < previousEnd) from = previousEnd;
    double? lo, hi;
    for (final f in frames) {
      if (f.timestamp < from || f.timestamp > w.end) continue;
      final v = measurement.measure(f, context);
      if (v == null) continue;
      lo = lo == null ? v : math.min(lo, v);
      hi = hi == null ? v : math.max(hi, v);
    }
    out.add((min: lo, max: hi));
    previousEnd = w.end;
  }
  return out;
}

/// The windows of the reps a developer take's script marks as done
/// without a fault, from the reps the app counts on it ([countAppReps]),
/// matched by position. `null` when the app does not count exactly the
/// script's reps, so positions cannot be trusted.
List<RepWindow>? goodRepWindows({
  required ExerciseDefinition exercise,
  required PoseFixture fixture,
  Side? nearSide,
}) {
  final reps = countAppReps(
    exercise: exercise,
    fixture: fixture,
    nearSide: nearSide,
  );
  final faults = fixture.labels.script.repFaults;
  if (reps.length != faults.length) return null;
  return [
    for (var i = 0; i < reps.length; i++)
      if (faults[i] == null) (start: reps[i].start, end: reps[i].end),
  ];
}

/// The windows of a dataset fixture's labelled reps with the given label.
List<RepWindow> labelledRepWindows(
  PoseFixture fixture, {
  required bool correct,
}) => [
  for (final r in fixture.labels.reps)
    if (r.correct == correct) (start: r.start, end: r.end),
];

/// The [q] quantile (0 to 1) of [values] by linear interpolation between
/// order statistics; `null` when empty.
double? quantile(Iterable<double> values, double q) {
  if (q < 0 || q > 1) throw ArgumentError.value(q, 'q', 'must be in [0, 1]');
  final s = values.toList()..sort();
  if (s.isEmpty) return null;
  final pos = q * (s.length - 1);
  final lo = pos.floor(), hi = pos.ceil();
  return s[lo] + (s[hi] - s[lo]) * (pos - lo);
}
