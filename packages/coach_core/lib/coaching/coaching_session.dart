import '../pose/landmark_smoother.dart';
import '../pose/pose_frame.dart';
import 'exercise.dart';
import 'measurement.dart';
import 'movement.dart';
import 'plausibility.dart';

/// Runs one exercise over a stream of raw pose frames: plausibility check
/// (side views), EMA smoothing, driver measurement and rep counting or hold
/// timing.
///
/// Frames go in raw, in capture order, straight from the adapter. A side
/// view frame whose facing direction disagrees with [nearSide] is not
/// measurable and is kept out of the smoother, so a left/right swap never
/// leaks into the smoothed positions.
final class CoachingSession {
  CoachingSession({
    required this.exercise,
    Side? nearSide,
    LandmarkSmoother? smoother,
    double minLikelihood = PoseFrame.defaultMinLikelihood,
  }) : context = _context(exercise, nearSide, minLikelihood),
       _smoother = smoother ?? LandmarkSmoother(minLikelihood: minLikelihood),
       _reps = switch (exercise.movement) {
         final RepCycle c => RepCounter(c),
         HoldDefinition() => null,
       },
       _hold = switch (exercise.movement) {
         final HoldDefinition h => HoldTimer(h),
         RepCycle() => null,
       };

  final ExerciseDefinition exercise;
  final MeasureContext context;
  final LandmarkSmoother _smoother;
  final RepCounter? _reps;
  final HoldTimer? _hold;
  final List<RepResult> _completed = [];

  /// Completed reps so far, in order.
  List<RepResult> get reps => List.unmodifiable(_completed);

  int get repCount => _completed.length;

  /// Total time in position, for hold exercises.
  Duration get held => _hold?.held ?? Duration.zero;

  MovementPhase get phase => _reps?.phase ?? _hold!.phase;

  /// Processes the next raw frame.
  FrameResult addFrame(PoseFrame raw) {
    final plausible =
        raw.landmarks.isNotEmpty &&
        (context.nearSide == null ||
            isPlausibleSideView(
              raw,
              nearSide: context.nearSide!,
              minLikelihood: context.minLikelihood,
            ));
    final smoothed = plausible ? _smoother.smooth(raw) : null;
    final value = smoothed == null
        ? null
        : exercise.movement.driver.measure(smoothed, context);
    RepResult? completed;
    if (_reps case final reps?) {
      if (reps.update(value)) {
        completed = RepResult(number: reps.count, completedAt: raw.timestamp);
        _completed.add(completed);
      }
    } else {
      _hold!.update(raw.timestamp, value);
    }
    return FrameResult(
      timestamp: raw.timestamp,
      plausible: plausible,
      driver: value,
      phase: phase,
      repCount: repCount,
      completedRep: completed,
    );
  }

  static MeasureContext _context(
    ExerciseDefinition exercise,
    Side? nearSide,
    double minLikelihood,
  ) {
    if (exercise.needsNearSide && nearSide == null) {
      throw ArgumentError.value(
        nearSide,
        'nearSide',
        '${exercise.id} is a side view and needs the near side from setup',
      );
    }
    return MeasureContext(
      view: exercise.cameraView,
      nearSide: exercise.needsNearSide ? nearSide : null,
      minLikelihood: minLikelihood,
    );
  }
}

/// A completed rep.
final class RepResult {
  const RepResult({required this.number, required this.completedAt});

  /// 1-based rep number within the session.
  final int number;

  /// Timestamp of the frame that returned to the top.
  final Duration completedAt;

  @override
  String toString() => 'RepResult(#$number at $completedAt)';
}

/// What one frame did.
final class FrameResult {
  const FrameResult({
    required this.timestamp,
    required this.plausible,
    required this.driver,
    required this.phase,
    required this.repCount,
    this.completedRep,
  });

  final Duration timestamp;

  /// `false` for a frame with no pose, or a side-view frame that failed the
  /// plausibility check.
  final bool plausible;

  /// The smoothed driver value, or `null` if not measurable this frame.
  final double? driver;

  final MovementPhase phase;
  final int repCount;

  /// Set on the frame that completed a rep.
  final RepResult? completedRep;
}
