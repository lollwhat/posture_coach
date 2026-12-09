import '../fixtures/recording_script.dart';
import '../geometry/geometry.dart';
import '../pose/joint.dart';
import '../pose/landmark.dart';
import '../pose/pose_frame.dart';

/// An anatomical side of the body.
enum Side {
  left,
  right;

  Side get other => this == left ? right : left;

  /// Throws [FormatException] for an unknown name.
  static Side fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown side "$name"'));
}

/// Which side a measurement reads, as written in exercise files.
///
/// [near] and [far] are for side views only and resolve through
/// [MeasureContext.nearSide], which the setup fixes (PP-1, D12). [coached]
/// and [uncoached] are for exercises whose file names their coached sides
/// (`coachedSides`, R6) and resolve through [MeasureContext.coachedSide]:
/// the side being coached in this part of the set, in any view. [mean]
/// averages the left and right values and is not measurable unless both are.
enum SideSelector {
  left,
  right,
  near,
  far,
  coached,
  uncoached,
  mean;

  /// Whether this is [coached] or [uncoached].
  bool get isCoachedOrNot => this == coached || this == uncoached;

  /// Throws [FormatException] for an unknown name.
  static SideSelector fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown side selector "$name"'));
}

/// A body point without its side, as named in exercise files: `knee` plus a
/// [Side] gives [Joint.leftKnee] or [Joint.rightKnee]. Only [nose] has no
/// side.
enum BodyPoint {
  nose,
  eyeInner,
  eye,
  eyeOuter,
  ear,
  mouth,
  shoulder,
  elbow,
  wrist,
  pinky,

  /// The index fingertip: [Joint.leftIndex] or [Joint.rightIndex].
  indexFinger,
  thumb,
  hip,
  knee,
  ankle,
  heel,
  footIndex;

  bool get isSided => this != nose;

  /// The [Joint] for this point on [side]; [side] is ignored for [nose].
  Joint joint(Side side) {
    if (!isSided) return Joint.nose;
    // `index` is reserved on enums, so the joint name differs here.
    final base = this == indexFinger ? 'index' : name;
    final suffix = base[0].toUpperCase() + base.substring(1);
    return _joints['${side.name}$suffix']!;
  }

  /// Throws [FormatException] for an unknown name.
  static BodyPoint fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown body point "$name"'));

  static final _joints = Joint.values.asNameMap();
}

/// What a measurement needs to know beyond the frame.
final class MeasureContext {
  ///
  /// In a side view the side being coached is the side facing the camera
  /// (R6: the person turns round for the other side), so [coachedSide]
  /// defaults to [nearSide] there and must not differ from it.
  MeasureContext({
    required this.view,
    this.nearSide,
    Side? coachedSide,
    this.minLikelihood = PoseFrame.defaultMinLikelihood,
  }) : coachedSide = coachedSide ?? nearSide {
    if (view == CameraView.side && nearSide == null) {
      throw ArgumentError.value(
        nearSide,
        'nearSide',
        'is required for a side view',
      );
    }
    if (view == CameraView.side && this.coachedSide != nearSide) {
      throw ArgumentError.value(
        coachedSide,
        'coachedSide',
        'must be the near side in a side view',
      );
    }
  }

  final CameraView view;

  /// The side facing the camera in a side view, fixed at setup. `null` in a
  /// front view.
  final Side? nearSide;

  /// The side being coached (R6), for [SideSelector.coached] and
  /// [SideSelector.uncoached]: the near side in a side view; in a front
  /// view, given by the session, or `null` when nothing reads it.
  final Side? coachedSide;

  /// Landmarks below this likelihood are not measurable.
  final double minLikelihood;

  /// Resolves [selector] to a single side, or `null` for [SideSelector.mean].
  Side? resolve(SideSelector selector) => switch (selector) {
    SideSelector.left => Side.left,
    SideSelector.right => Side.right,
    SideSelector.near => _near(),
    SideSelector.far => _near().other,
    SideSelector.coached => _coached(),
    SideSelector.uncoached => _coached().other,
    SideSelector.mean => null,
  };

  Side _coached() =>
      coachedSide ??
      (throw StateError('coached/uncoached used without a coached side'));

  Side _near() =>
      nearSide ??
      (throw StateError('near/far used without a near side (front view)'));

  Landmark? point(PoseFrame frame, BodyPoint p, Side side) =>
      frame.landmark(p.joint(side), minLikelihood: minLikelihood);

  /// The body-size reference that scale-free distances are divided by
  /// (D12): shoulder width in a front view, near-side torso length
  /// (shoulder to hip) in a side view. `null` if not measurable or zero.
  double? bodySize(PoseFrame frame) {
    final d = switch (view) {
      CameraView.front => distance(
        point(frame, BodyPoint.shoulder, Side.left),
        point(frame, BodyPoint.shoulder, Side.right),
      ),
      CameraView.side => distance(
        point(frame, BodyPoint.shoulder, _near()),
        point(frame, BodyPoint.hip, _near()),
      ),
    };
    return (d == null || d == 0) ? null : d;
  }
}

/// One of the fixed measurement types (D12). Exercise files combine them;
/// only a new kind of measurement needs code.
///
/// JSON forms:
/// - `{"type": "jointAngle", "points": [a, vertex, c], "side": s}`: interior
///   angle at the vertex, degrees `[0, 180]`.
/// - `{"type": "segmentTilt", "points": [from, to], "side": s}`: angle of
///   from → to against straight up, degrees `[0, 180]`.
/// - `{"type": "verticalOffset", "points": [from, to], "side": s}`: how far
///   `to` is above `from`, divided by the body-size reference
///   ([MeasureContext.bodySize]); negative when below.
/// - `{"type": "leftRightDifference", "of": m, "absolute": bool}`: the inner
///   measurement `m` (written without `side`) on the left minus on the
///   right, or its absolute value.
///
/// `points` are [BodyPoint] names and `side` a [SideSelector] name.
sealed class Measurement {
  const Measurement();

  /// Throws [FormatException] if [json] is malformed.
  factory Measurement.fromJson(Map<String, Object?> json) =>
      _parse(json, insideDifference: false);

  /// The value in [frame], or `null` if not measurable.
  double? measure(PoseFrame frame, MeasureContext context);

  /// Whether this reads near or far sides, which only a side view has.
  bool get usesNearOrFar;

  /// Whether this reads the coached or uncoached side (R6), which only an
  /// exercise that names its coached sides has.
  bool get usesCoachedSide;

  /// The joints this reads, for highlighting (FC-4).
  Set<Joint> joints(MeasureContext context);
}

/// A measurement on one side (or the mean of both) from a list of points.
sealed class SidedMeasurement extends Measurement {
  SidedMeasurement(List<BodyPoint> points, this.side)
    : points = List.unmodifiable(points);

  final List<BodyPoint> points;

  /// `null` only inside a [LeftRightDifference] or when no point has a side.
  final SideSelector? side;

  /// The value using the points on [side].
  double? measureOn(PoseFrame frame, MeasureContext context, Side side);

  @override
  double? measure(PoseFrame frame, MeasureContext context) {
    final selector =
        side ??
        (points.any((p) => p.isSided)
            ? (throw StateError('$runtimeType needs a side here'))
            : SideSelector.left);
    final s = context.resolve(selector);
    if (s != null) return measureOn(frame, context, s);
    final l = measureOn(frame, context, Side.left);
    final r = measureOn(frame, context, Side.right);
    return (l == null || r == null) ? null : (l + r) / 2;
  }

  @override
  bool get usesNearOrFar =>
      side == SideSelector.near || side == SideSelector.far;

  @override
  bool get usesCoachedSide => side?.isCoachedOrNot ?? false;

  @override
  Set<Joint> joints(MeasureContext context) {
    final s = context.resolve(side ?? SideSelector.mean);
    final sides = s == null ? Side.values : [s];
    return {
      for (final side in sides)
        for (final p in points) p.joint(side),
    };
  }

  Landmark? _p(PoseFrame f, MeasureContext c, int i, Side s) =>
      c.point(f, points[i], s);
}

final class JointAngle extends SidedMeasurement {
  JointAngle(super.points, super.side) {
    _checkCount(points, 3, 'jointAngle');
  }

  @override
  double? measureOn(PoseFrame frame, MeasureContext context, Side side) =>
      jointAngle(
        _p(frame, context, 0, side),
        _p(frame, context, 1, side),
        _p(frame, context, 2, side),
      );
}

final class SegmentTilt extends SidedMeasurement {
  SegmentTilt(super.points, super.side) {
    _checkCount(points, 2, 'segmentTilt');
  }

  @override
  double? measureOn(PoseFrame frame, MeasureContext context, Side side) =>
      tiltFromVertical(
        _p(frame, context, 0, side),
        _p(frame, context, 1, side),
      );
}

final class VerticalOffset extends SidedMeasurement {
  VerticalOffset(super.points, super.side) {
    _checkCount(points, 2, 'verticalOffset');
  }

  @override
  double? measureOn(PoseFrame frame, MeasureContext context, Side side) {
    final h = heightAbove(
      _p(frame, context, 0, side),
      _p(frame, context, 1, side),
    );
    final size = context.bodySize(frame);
    return (h == null || size == null) ? null : h / size;
  }
}

final class LeftRightDifference extends Measurement {
  LeftRightDifference(this.of, {this.absolute = false}) {
    if (of.side != null) {
      throw const FormatException(
        'leftRightDifference: the inner measurement must not have a "side"',
      );
    }
  }

  final SidedMeasurement of;
  final bool absolute;

  @override
  double? measure(PoseFrame frame, MeasureContext context) {
    final l = of.measureOn(frame, context, Side.left);
    final r = of.measureOn(frame, context, Side.right);
    if (l == null || r == null) return null;
    return absolute ? (l - r).abs() : l - r;
  }

  @override
  bool get usesNearOrFar => false;

  @override
  bool get usesCoachedSide => false;

  @override
  Set<Joint> joints(MeasureContext context) => {
    for (final side in Side.values)
      for (final p in of.points) p.joint(side),
  };
}

void _checkCount(List<BodyPoint> points, int n, String type) {
  if (points.length != n) {
    throw FormatException('$type: needs $n points, got ${points.length}');
  }
}

Measurement _parse(
  Map<String, Object?> json, {
  required bool insideDifference,
}) {
  final type = switch (json['type']) {
    final String t => t,
    _ => throw FormatException('Measurement: "type" must be a string', json),
  };
  if (type == 'leftRightDifference') {
    if (insideDifference) {
      throw const FormatException(
        'leftRightDifference cannot contain another leftRightDifference',
      );
    }
    final inner = switch (json['of']) {
      final Map<String, Object?> m => _parse(m, insideDifference: true),
      _ => throw FormatException(
        'leftRightDifference: "of" must be a map',
        json,
      ),
    };
    return LeftRightDifference(
      inner as SidedMeasurement,
      absolute: switch (json['absolute']) {
        null => false,
        final bool b => b,
        _ => throw FormatException(
          'leftRightDifference: "absolute" must be a bool',
          json,
        ),
      },
    );
  }
  final points = switch (json['points']) {
    final List<Object?> l => [
      for (final p in l)
        switch (p) {
          final String s => BodyPoint.fromName(s),
          _ => throw FormatException('Measurement: points must be names', json),
        },
    ],
    _ => throw FormatException('Measurement: "points" must be a list', json),
  };
  final side = switch (json['side']) {
    null => null,
    final String s => SideSelector.fromName(s),
    _ => throw FormatException('Measurement: "side" must be a string', json),
  };
  final sided = points.any((p) => p.isSided);
  if (!insideDifference && sided && side == null) {
    throw FormatException('$type: "side" is required', json);
  }
  if (insideDifference && !sided) {
    throw FormatException(
      'leftRightDifference: inner $type needs a point with a side',
      json,
    );
  }
  return switch (type) {
    'jointAngle' => JointAngle(points, side),
    'segmentTilt' => SegmentTilt(points, side),
    'verticalOffset' => VerticalOffset(points, side),
    _ => throw FormatException('Unknown measurement type "$type"', json),
  };
}
