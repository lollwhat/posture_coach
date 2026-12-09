import '../pose/landmark_smoother.dart';
import '../pose/pose_frame.dart';
import 'exercise.dart';
import 'form_rule_evaluator.dart';
import 'leg_swap_repair.dart';
import 'measurement.dart';
import 'movement.dart';
import 'plausibility.dart';

/// Runs one exercise over a stream of raw pose frames: plausibility check
/// (side views), EMA smoothing, driver measurement, rep counting or hold
/// timing, and form rules with cues and per-rep flags. Rep exercises cue
/// once per rep, at its end ([CueMode.perRep], D34); holds cue as rules fire
/// ([CueMode.timed]).
///
/// Frames go in raw, in capture order, straight from the adapter. In a split
/// stance (the setup has a leading foot, side views only) each frame first
/// has any left/right leg label swap repaired ([repairLegSwap], M14), so
/// everything after it sees the repaired frame. A side-view frame that
/// fails the plausibility check (its depth order disagrees with [nearSide],
/// e.g. a left/right swap) is not measurable and is kept out of the
/// smoother, so it never leaks into the smoothed positions.
///
/// One session coaches one side of a per-side set (R6): rules that read
/// the coached side ([SideSelector.coached]) read [nearSide] in a side
/// view and `coachedSide` in a front view.
final class CoachingSession {
  CoachingSession({
    required ExerciseDefinition exercise,
    Side? nearSide,
    Side? coachedSide,
    LandmarkSmoother? smoother,
    double minLikelihood = PoseFrame.defaultMinLikelihood,
    Duration cueGap = Duration.zero,
  }) : this._(
         exercise,
         _context(exercise, nearSide, coachedSide, minLikelihood),
         smoother ?? LandmarkSmoother(minLikelihood: minLikelihood),
         cueGap,
       );

  CoachingSession._(
    this.exercise,
    this.context,
    LandmarkSmoother smoother,
    Duration cueGap,
  ) : _smoother = _checked(smoother, context),
      _rules = FormRuleEvaluator(
        rules: exercise.rules,
        cueTexts: exercise.cues,
        context: context,
        cueGap: cueGap,
        mode: switch (exercise.movement) {
          RepCycle() => CueMode.perRep,
          HoldDefinition() => CueMode.timed,
        },
      ),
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
  final FormRuleEvaluator _rules;
  final RepCounter? _reps;
  final HoldTimer? _hold;
  final List<RepResult> _completed = [];

  /// Completed reps so far, in order.
  List<RepResult> get reps => List.unmodifiable(_completed);

  int get repCount => _completed.length;

  /// Total time in position, for hold exercises.
  Duration get held => _hold?.held ?? Duration.zero;

  MovementPhase get phase => _reps?.phase ?? _hold!.phase;

  /// [raw] with a left/right leg label swap repaired ([repairLegSwap]) when
  /// the exercise is a split stance seen from the side (its setup has a
  /// leading foot and the session has a near side); otherwise [raw] itself.
  /// [addFrame] calls this first; repairing a frame twice changes nothing,
  /// so a caller that needs the repaired frame too (the framing check in
  /// [LiveCoach]) can repair before passing it in.
  PoseFrame repair(PoseFrame raw) {
    final lead = exercise.setup.leadingFoot;
    final near = context.nearSide;
    if (lead == null || near == null) return raw;
    return repairLegSwap(
      raw,
      nearSide: near,
      leadingFoot: lead,
      minLikelihood: context.minLikelihood,
    );
  }

  /// Processes the next raw frame.
  FrameResult addFrame(PoseFrame frame) {
    final raw = repair(frame);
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
    var repDone = false;
    if (_reps case final reps?) {
      repDone = reps.update(value);
    } else {
      _hold!.update(raw.timestamp, value);
    }
    final form = _rules.update(
      at: raw.timestamp,
      frame: smoothed,
      phase: phase,
      repCompleted: repDone,
    );
    RepResult? completed;
    if (repDone) {
      completed = RepResult(
        number: _reps!.count,
        completedAt: raw.timestamp,
        flaggedRules: form.repFlags!,
      );
      _completed.add(completed);
    }
    return FrameResult(
      timestamp: raw.timestamp,
      plausible: plausible,
      smoothed: smoothed,
      driver: value,
      phase: phase,
      repCount: repCount,
      completedRep: completed,
      cue: form.cue,
    );
  }

  /// Tells the session that frames stopped arriving (coaching paused,
  /// PP-5). Completed reps and hold time are kept; the rep or unbroken hold
  /// in progress is dropped, so nothing that happened unseen is counted:
  /// the next rep starts from the top, and the hold timer restarts from the
  /// next in-position frame.
  void breakContinuity() {
    _reps?.breakContinuity();
    _hold?.breakContinuity();
    _rules.breakContinuity();
  }

  static LandmarkSmoother _checked(LandmarkSmoother s, MeasureContext c) {
    if (s.minLikelihood != c.minLikelihood) {
      throw ArgumentError.value(
        s.minLikelihood,
        'smoother.minLikelihood',
        'must match the session minLikelihood ${c.minLikelihood}',
      );
    }
    return s;
  }

  static MeasureContext _context(
    ExerciseDefinition exercise,
    Side? nearSide,
    Side? coachedSide,
    double minLikelihood,
  ) {
    if (exercise.needsNearSide && nearSide == null) {
      throw ArgumentError.value(
        nearSide,
        'nearSide',
        '${exercise.id} is a side view and needs the near side from setup',
      );
    }
    if (exercise.needsCoachedSide && coachedSide == null) {
      throw ArgumentError.value(
        coachedSide,
        'coachedSide',
        '${exercise.id} reads the coached side and needs it',
      );
    }
    final near = exercise.needsNearSide ? nearSide : null;
    // R6: a side view coaches its near side; a front view the side given.
    return MeasureContext(
      view: exercise.cameraView,
      nearSide: near,
      coachedSide: near ?? coachedSide,
      minLikelihood: minLikelihood,
    );
  }
}

/// A completed rep with its form flags (FC-7).
final class RepResult {
  RepResult({
    required this.number,
    required this.completedAt,
    required List<String> flaggedRules,
  }) : flaggedRules = List.unmodifiable(flaggedRules);

  /// 1-based rep number within the session.
  final int number;

  /// Timestamp of the frame that returned to the top.
  final Duration completedAt;

  /// Ids of the form rules that fired during the rep, in rule order. Empty
  /// for a rep with no flags.
  final List<String> flaggedRules;

  bool get flagged => flaggedRules.isNotEmpty;

  @override
  String toString() =>
      'RepResult(#$number at $completedAt, flags: $flaggedRules)';
}

/// What one frame did.
final class FrameResult {
  const FrameResult({
    required this.timestamp,
    required this.plausible,
    this.smoothed,
    required this.driver,
    required this.phase,
    required this.repCount,
    this.completedRep,
    this.cue,
  });

  final Duration timestamp;

  /// `false` for a frame with no pose, or a side-view frame that failed the
  /// plausibility check.
  final bool plausible;

  /// The smoothed frame the driver and form rules read, or `null` if this
  /// frame was not measurable. Exposed for offline evaluation tools.
  final PoseFrame? smoothed;

  /// The smoothed driver value, or `null` if not measurable this frame.
  final double? driver;

  final MovementPhase phase;
  final int repCount;

  /// Set on the frame that completed a rep.
  final RepResult? completedRep;

  /// The cue to give on this frame, if any (FC-4, FC-5).
  final Cue? cue;
}
