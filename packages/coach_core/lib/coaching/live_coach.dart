import '../pose/joint.dart';
import '../pose/pose_frame.dart';
import 'coaching_session.dart';
import 'exercise.dart';
import 'measurement.dart';
import 'movement.dart';
import 'plausibility.dart';

/// Whether one frame shows what the exercise needs (PP-2, PP-5).
final class FramingCheck {
  FramingCheck({required Set<Joint> missing, required this.wrongSide})
    : missing = Set.unmodifiable(missing);

  /// Checks [raw] (`null` when no pose was found) against the joints
  /// [exercise] needs.
  factory FramingCheck.of(
    PoseFrame? raw, {
    required ExerciseDefinition exercise,
    required MeasureContext context,
  }) {
    final required = exercise.requiredJoints(context);
    if (raw == null) return FramingCheck(missing: required, wrongSide: false);
    final missing = {
      for (final j in required)
        if (raw.landmark(j, minLikelihood: context.minLikelihood) == null) j,
    };
    // Only judged when the shoulders and hips are all measurable; otherwise
    // the problem is reported as missing joints.
    final wrongSide =
        context.nearSide != null &&
        missing.isEmpty &&
        !isPlausibleSideView(
          raw,
          nearSide: context.nearSide!,
          minLikelihood: context.minLikelihood,
        );
    return FramingCheck(missing: missing, wrongSide: wrongSide);
  }

  /// Required joints that are absent or below the likelihood cutoff.
  final Set<Joint> missing;

  /// Side views only: every required joint is measurable, but depth says the
  /// other side is nearest the camera (the person faces the other way, or
  /// ML Kit swapped left and right in this frame).
  final bool wrongSide;

  bool get ok => missing.isEmpty && !wrongSide;
}

/// Where a live coaching run is up to.
enum CoachStage {
  /// Setup: waiting for every required joint to be measurable (PP-2).
  framing,

  /// Reps or the hold are being counted and form rules run.
  coaching,

  /// The person left the frame for longer than [LiveCoachSettings.pauseAfter]
  /// (PP-5): counting and cues are paused until they are back.
  paused,
}

/// A stage change, reported once on the frame that caused it.
enum CoachEvent { started, paused, resumed }

/// Timing settings for [LiveCoach].
///
/// All three are **engineering settings, provisional**: chosen so the flow
/// is usable, not measured and not clinical. Revisit after device testing.
final class LiveCoachSettings {
  const LiveCoachSettings({
    this.readyAfter = const Duration(seconds: 1),
    this.pauseAfter = const Duration(seconds: 2),
    this.cueGap = const Duration(seconds: 3),
  });

  /// How long every required joint must stay measurable, without a break,
  /// before coaching starts or resumes (PP-2). Stops a single good frame
  /// from starting the count while the person is still walking into place.
  final Duration readyAfter;

  /// How long the framing must stay bad, without a break, before coaching
  /// pauses (PP-5). Shorter gaps are left to the rep engine, which treats
  /// them as "not measurable".
  final Duration pauseAfter;

  /// Hold exercises only: minimum time between two spoken cues (FC-5),
  /// about the spoken length of a cue, so cues never overlap. Rep exercises
  /// give at most one cue per rep instead (D34).
  final Duration cueGap;
}

/// What one frame did to a [LiveCoach].
final class CoachUpdate {
  const CoachUpdate({
    required this.stage,
    required this.framing,
    this.event,
    this.result,
  });

  /// The stage after this frame.
  final CoachStage stage;
  final FramingCheck framing;
  final CoachEvent? event;

  /// The rep engine's result, only for frames it processed (while coaching).
  final FrameResult? result;
}

/// One exercise coached live (PP-2, PP-5, FC-6, FC-7): gates a
/// [CoachingSession] on framing.
///
/// - **Framing**: frames are only checked, never counted. Coaching starts
///   once the framing has been good for [LiveCoachSettings.readyAfter].
/// - **Coaching**: every frame goes to the session. If the framing stays bad
///   for [LiveCoachSettings.pauseAfter], the run pauses.
/// - **Paused**: frames are not given to the session, so no rep is counted
///   and no cue is given. It resumes like it starts. Reps counted before the
///   pause are kept; a rep or hold in progress when the pause began is
///   dropped ([CoachingSession.breakContinuity]).
final class LiveCoach {
  LiveCoach({
    required this.exercise,
    Side? nearSide,
    this.settings = const LiveCoachSettings(),
    double minLikelihood = PoseFrame.defaultMinLikelihood,
  }) : session = CoachingSession(
         exercise: exercise,
         nearSide: nearSide,
         minLikelihood: minLikelihood,
         cueGap: settings.cueGap,
       );

  final ExerciseDefinition exercise;
  final LiveCoachSettings settings;
  final CoachingSession session;

  CoachStage get stage => _stage;
  CoachStage _stage = CoachStage.framing;

  /// Start of the current unbroken run of good frames (framing, paused) or
  /// bad frames (coaching).
  Duration? _runStart;

  /// Processes the detector result captured at [at]; [raw] is `null` when
  /// no pose was found. Call in capture order.
  CoachUpdate addFrame(Duration at, PoseFrame? raw) {
    final framing = FramingCheck.of(
      raw,
      exercise: exercise,
      context: session.context,
    );
    CoachEvent? event;
    FrameResult? result;
    if (_stage == CoachStage.coaching) {
      result = session.addFrame(
        raw ??
            PoseFrame(
              timestamp: at,
              imageWidth: 0,
              imageHeight: 0,
              landmarks: const {},
            ),
      );
      if (framing.ok) {
        _runStart = null;
      } else if (at - (_runStart ??= at) >= settings.pauseAfter) {
        _stage = CoachStage.paused;
        _runStart = null;
        session.breakContinuity();
        event = CoachEvent.paused;
      }
    } else if (!framing.ok) {
      _runStart = null;
    } else if (at - (_runStart ??= at) >= settings.readyAfter) {
      event = _stage == CoachStage.framing
          ? CoachEvent.started
          : CoachEvent.resumed;
      _stage = CoachStage.coaching;
      _runStart = null;
    }
    return CoachUpdate(
      stage: _stage,
      framing: framing,
      event: event,
      result: result,
    );
  }

  /// Pauses coaching at once, e.g. when the camera stops because the app
  /// went to the background (NF-13). Reps so far are kept, and coaching
  /// resumes like after any pause. Returns whether the stage changed.
  bool interrupt() {
    _runStart = null;
    if (_stage != CoachStage.coaching) return false;
    _stage = CoachStage.paused;
    session.breakContinuity();
    return true;
  }

  /// What was done so far (FC-7).
  ExerciseSummary summary() => ExerciseSummary.of(session);
}

/// The result of one coached exercise (FC-7): reps or hold time, and which
/// reps were flagged by which rule.
final class ExerciseSummary {
  ExerciseSummary({
    required this.exerciseId,
    required this.isHold,
    required List<RepResult> reps,
    required this.held,
  }) : reps = List.unmodifiable(reps);

  factory ExerciseSummary.of(CoachingSession session) => ExerciseSummary(
    exerciseId: session.exercise.id,
    isHold: session.exercise.movement is HoldDefinition,
    reps: session.reps,
    held: session.held,
  );

  final String exerciseId;

  /// Whether the exercise is a timed hold rather than counted reps.
  final bool isHold;

  /// Every completed rep with its flags, in order.
  final List<RepResult> reps;

  /// Total time in position, for hold exercises.
  final Duration held;

  int get repCount => reps.length;

  /// Reps with at least one form flag.
  int get flaggedRepCount => reps.where((r) => r.flagged).length;

  /// Number of reps each rule flagged, by rule id; rules that flagged no
  /// rep are absent.
  Map<String, int> get flaggedRepsByRule {
    final out = <String, int>{};
    for (final r in reps) {
      for (final id in r.flaggedRules) {
        out[id] = (out[id] ?? 0) + 1;
      }
    }
    return out;
  }
}
