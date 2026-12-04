import '../pose/pose_frame.dart';
import 'exercise.dart';
import 'form_rule.dart';
import 'measurement.dart';
import 'movement.dart';

/// The good-rep target of [exercise] (D42, M4): the driver level a rep must
/// reach to count without a depth cue, in driver units. `null` for a hold.
///
/// Starts from the driver's [RepCycle.bottomLevel] (a rep must reach it to
/// count at all) and is tightened by every enabled **depth rule**: a per-rep
/// rule on the same measurement as the driver (same type, points and side
/// selector) that flags a rep for not going far enough. For a
/// [Direction.decreasing] driver that is a [RuleEvaluation.repMinimum] rule
/// with [Comparison.greaterThan], and the smaller value is kept; for an
/// [Direction.increasing] driver a [RuleEvaluation.repMaximum] rule with
/// [Comparison.lessThan], and the larger value is kept. Other rules on the
/// driver (for example one about not returning far enough to the start) are
/// ignored, so a target is never moved towards the start.
///
/// Side selectors are compared as written: a rule on `left` does not match a
/// driver on `near`, even when the near side is left.
double? goodRepTarget(ExerciseDefinition exercise) {
  final movement = exercise.movement;
  if (movement is! RepCycle) return null;
  final decreasing = movement.direction == Direction.decreasing;
  var target = movement.bottomLevel;
  for (final rule in exercise.rules) {
    if (!rule.enabled) continue;
    final isDepthRule = decreasing
        ? rule.evaluation == RuleEvaluation.repMinimum &&
              rule.comparison == Comparison.greaterThan
        : rule.evaluation == RuleEvaluation.repMaximum &&
              rule.comparison == Comparison.lessThan;
    if (!isDepthRule || !_sameMeasurement(rule.measurement, movement.driver)) {
      continue;
    }
    final t = rule.threshold!;
    if (decreasing ? t < target : t > target) target = t;
  }
  return target;
}

/// A point in image pixel coordinates of the upright image, as landmarks are
/// (x right, y down). Not mirrored for display: the caller applies the same
/// display transform as the skeleton.
final class ImagePoint {
  const ImagePoint(this.x, this.y);

  final double x;
  final double y;

  @override
  bool operator ==(Object other) =>
      other is ImagePoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'ImagePoint($x, $y)';
}

/// What to draw for the good-rep target in one frame (D42, M4), in image
/// pixel coordinates. See [targetGuide].
sealed class TargetGuide {
  const TargetGuide({
    required this.current,
    required this.target,
    required this.reached,
  });

  /// The driver's value in this frame, in driver units.
  final double current;

  /// [goodRepTarget], in driver units.
  final double target;

  /// Whether [current] is at or past [target] (towards the far end of the
  /// movement). Exactly at the target counts as reached, as it does for the
  /// depth rule, which fires only past its threshold.
  final bool reached;
}

/// A horizontal line for a [VerticalOffset] driver: where the `to` point
/// sits when the driver is at the target.
final class TargetLine extends TargetGuide {
  const TargetLine({
    required this.y,
    required this.left,
    required this.right,
    required super.current,
    required super.target,
    required super.reached,
  });

  /// Image y of the line.
  final double y;

  /// Image x of the line's ends; [left] < [right] in image coordinates.
  final double left;
  final double right;
}

/// An arc at a joint for a [JointAngle] driver.
final class TargetArc extends TargetGuide {
  const TargetArc({
    required this.vertex,
    required this.from,
    required this.to,
    required super.current,
    required super.target,
    required super.reached,
  });

  /// The joint the angle is measured at (the split squat's knee).
  final ImagePoint vertex;

  /// The outer points of the angle's two segments, in the order the
  /// measurement lists them (the split squat's hip and ankle), so the
  /// arc can be oriented.
  final ImagePoint from;
  final ImagePoint to;
}

/// How far a [TargetLine] reaches beyond the measured points at each end,
/// in body-size units ([MeasureContext.bodySize]). A display choice
/// (developer, 4 Dec, M4), not a threshold.
const targetLineMargin = 0.25;

/// What to draw for [exercise]'s good-rep target in [frame], or `null` when
/// there is nothing to draw this frame.
///
/// - [VerticalOffset] driver: a [TargetLine] at the image y where the `to`
///   point would sit at the target: the `from` point's y (mean of both sides
///   for `mean`) minus target × body size, since image y grows downwards. It
///   spans the x range of every point the driver reads, extended by
///   [targetLineMargin] × body size at each end.
/// - [JointAngle] driver on one side: a [TargetArc] at the vertex.
///
/// `null` for a hold (no target), when the driver is not measurable this
/// frame (a missing or low-likelihood landmark, zero body size, a
/// zero-length segment), for a [JointAngle] driver on `mean` (two vertices,
/// no single joint to draw at; developer, 4 Dec), and for any other driver
/// type ([SegmentTilt], [LeftRightDifference]), which has no guide yet.
///
/// Pass the same smoothed frame the live coach measures, so [TargetGuide.reached]
/// agrees with the depth cue. A `near` or `far` driver needs a side-view
/// [context], as for [Measurement.measure].
///
/// Coordinates are those of [frame]: already in the user's anatomical frame
/// with front-camera mirroring handled by the adapter, and not mirrored
/// again here.
TargetGuide? targetGuide(
  ExerciseDefinition exercise,
  MeasureContext context,
  PoseFrame frame,
) {
  final target = goodRepTarget(exercise);
  if (target == null) return null;
  final movement = exercise.movement as RepCycle;
  final driver = movement.driver;
  if (driver is! VerticalOffset && driver is! JointAngle) return null;
  if (driver is JointAngle &&
      context.resolve((driver.side ?? SideSelector.left)) == null) {
    return null;
  }
  final current = driver.measure(frame, context);
  if (current == null) return null;
  final reached = movement.direction == Direction.decreasing
      ? current <= target
      : current >= target;

  switch (driver) {
    case VerticalOffset(:final points, :final side):
      final size = context.bodySize(frame);
      if (size == null) return null;
      final s = context.resolve(side ?? SideSelector.left);
      final sides = s == null ? Side.values : [s];
      final fromYs = <double>[];
      final xs = <double>[];
      for (final sd in sides) {
        final from = context.point(frame, points[0], sd);
        final to = context.point(frame, points[1], sd);
        if (from == null || to == null) return null;
        fromYs.add(from.y);
        xs
          ..add(from.x)
          ..add(to.x);
      }
      final fromY = fromYs.reduce((a, b) => a + b) / fromYs.length;
      final margin = targetLineMargin * size;
      return TargetLine(
        y: fromY - target * size,
        left: xs.reduce((a, b) => a < b ? a : b) - margin,
        right: xs.reduce((a, b) => a > b ? a : b) + margin,
        current: current,
        target: target,
        reached: reached,
      );
    case JointAngle(:final points, :final side):
      final sd = context.resolve(side ?? SideSelector.left)!;
      final a = context.point(frame, points[0], sd);
      final v = context.point(frame, points[1], sd);
      final c = context.point(frame, points[2], sd);
      if (a == null || v == null || c == null) return null;
      return TargetArc(
        vertex: ImagePoint(v.x, v.y),
        from: ImagePoint(a.x, a.y),
        to: ImagePoint(c.x, c.y),
        current: current,
        target: target,
        reached: reached,
      );
    default:
      return null;
  }
}

/// Whether [a] and [b] read the same thing: same type, points in the same
/// order and the same side selector (or, for a difference, the same inner
/// measurement and the same `absolute`).
bool _sameMeasurement(Measurement a, Measurement b) => switch ((a, b)) {
  (final LeftRightDifference x, final LeftRightDifference y) =>
    x.absolute == y.absolute && _sameMeasurement(x.of, y.of),
  (final SidedMeasurement x, final SidedMeasurement y) =>
    x.runtimeType == y.runtimeType &&
        x.side == y.side &&
        x.points.length == y.points.length &&
        [
          for (var i = 0; i < x.points.length; i++) x.points[i] == y.points[i],
        ].every((same) => same),
  _ => false,
};
