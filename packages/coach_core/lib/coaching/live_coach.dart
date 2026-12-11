import '../pose/joint.dart';
import '../pose/orientation.dart';
import '../pose/pose_frame.dart';
import 'coaching_session.dart';
import 'exercise.dart';
import 'measurement.dart';
import 'movement.dart';
import 'plausibility.dart';
import 'target_guide.dart';
import 'target_hit.dart';

/// Whether one frame shows what the exercise needs (PP-2, PP-5).
final class FramingCheck {
  FramingCheck({
    required Set<Joint> missing,
    required this.wrongSide,
    this.upsideDown = false,
  }) : missing = Set.unmodifiable(missing);

  /// Checks [raw] (`null` when no pose was found) against the joints
  /// [exercise] needs. [upsideDown] is decided over recent frames by the
  /// caller ([LiveCoach]), not from this frame alone.
  factory FramingCheck.of(
    PoseFrame? raw, {
    required ExerciseDefinition exercise,
    required MeasureContext context,
    bool upsideDown = false,
  }) {
    final required = exercise.requiredJoints(context);
    if (raw == null) {
      return FramingCheck(
        missing: required,
        wrongSide: false,
        upsideDown: upsideDown,
      );
    }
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
    return FramingCheck(
      missing: missing,
      wrongSide: wrongSide,
      upsideDown: upsideDown,
    );
  }

  /// Required joints that are absent or below the likelihood cutoff.
  final Set<Joint> missing;

  /// Side views only: every required joint is measurable, but depth says the
  /// other side is nearest the camera (the person faces the other way, or
  /// ML Kit swapped left and right in this frame).
  final bool wrongSide;

  /// The phone looks upside down (camera at the bottom): in most frames of
  /// the last [LiveCoachSettings.upsideDownWindow] in which it could be
  /// told, the head was below the hips ([headBelowHips]). Inverted
  /// landmarks make the rep counter count nonsense (docs/progress.md known
  /// issues, 28 Nov), so coaching never runs while this is true.
  final bool upsideDown;

  bool get ok => missing.isEmpty && !wrongSide && !upsideDown;
}

/// Where a live coaching run is up to.
enum CoachStage {
  /// Setup: waiting for every required joint to be measurable (PP-2).
  framing,

  /// Reps or the hold are being counted and form rules run.
  coaching,

  /// The person left the frame for longer than [LiveCoachSettings.pauseAfter]
  /// (PP-5), or the phone turned upside down ([FramingCheck.upsideDown]):
  /// counting and cues are paused until the framing is good again.
  paused,
}

/// A stage change, reported once on the frame that caused it.
enum CoachEvent { started, paused, resumed }

/// Timing settings for [LiveCoach].
///
/// All four are **engineering settings, provisional**: chosen so the flow
/// is usable, not measured and not clinical. Revisit after device testing.
final class LiveCoachSettings {
  const LiveCoachSettings({
    this.readyAfter = const Duration(seconds: 1),
    this.pauseAfter = const Duration(seconds: 2),
    this.cueGap = const Duration(seconds: 3),
    this.upsideDownWindow = const Duration(seconds: 1),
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

  /// How far back [FramingCheck.upsideDown] looks: the phone counts as
  /// upside down when most frames in this window that could be told had
  /// the head below the hips. **Engineering choice, not a clinical
  /// threshold** (developer's decision, 3 Dec): the same 1 s as
  /// [readyAfter], so the rule reacts about as fast as framing does.
  final Duration upsideDownWindow;
}

/// What one frame did to a [LiveCoach].
final class CoachUpdate {
  const CoachUpdate({
    required this.stage,
    required this.framing,
    this.event,
    this.result,
    this.target,
    this.targetHit = false,
  });

  /// The stage after this frame.
  final CoachStage stage;
  final FramingCheck framing;
  final CoachEvent? event;

  /// The rep engine's result, only for frames it processed (while coaching).
  final FrameResult? result;

  /// The good-rep target to draw for this frame ([targetGuide], D42, M4),
  /// measured on [result]'s smoothed frame and the session's context, so
  /// its [TargetGuide.reached] agrees with the depth cue. `null` outside
  /// the coaching stage, for a frame that was not measurable, and for a
  /// hold.
  final TargetGuide? target;

  /// Whether this frame is the first of its rep to reach [target]
  /// ([TargetHitTracker], target mode, D61): at most once per rep.
  final bool targetHit;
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
/// - **Upside down** ([FramingCheck.upsideDown]): never starts or resumes;
///   while coaching it pauses at once, without waiting for
///   [LiveCoachSettings.pauseAfter], and the frame is not given to the
///   session. Any single frame with the head below the hips reaches the
///   session only as "not measurable" (developer's decisions, 3 Dec).
final class LiveCoach {
  LiveCoach({
    required this.exercise,
    Side? nearSide,
    Side? coachedSide,
    this.settings = const LiveCoachSettings(),
    double minLikelihood = PoseFrame.defaultMinLikelihood,
  }) : session = CoachingSession(
         exercise: exercise,
         nearSide: nearSide,
         coachedSide: coachedSide,
         minLikelihood: minLikelihood,
         cueGap: settings.cueGap,
       );

  final ExerciseDefinition exercise;
  final LiveCoachSettings settings;
  final CoachingSession session;

  CoachStage get stage => _stage;
  CoachStage _stage = CoachStage.framing;

  final _hits = TargetHitTracker();

  /// Start of the current unbroken run of good frames (framing, paused) or
  /// bad frames (coaching).
  Duration? _runStart;

  /// [headBelowHips] of recent frames where it could be told, oldest
  /// first, kept for [LiveCoachSettings.upsideDownWindow].
  final _orientation = <(Duration, bool)>[];

  /// Adds [below] (this frame's [headBelowHips]) to the window and says
  /// whether most of the window is upside down.
  bool _upsideDown(Duration at, bool? below) {
    if (below != null) _orientation.add((at, below));
    _orientation.removeWhere((e) => at - e.$1 > settings.upsideDownWindow);
    final n = _orientation.where((e) => e.$2).length;
    return n > _orientation.length - n;
  }

  /// Processes the detector result captured at [at]; [detected] is `null`
  /// when no pose was found. Call in capture order.
  CoachUpdate addFrame(Duration at, PoseFrame? detected) {
    // Repaired once here so the framing check and the session judge the
    // same frame (M14): the repair swaps the hips, which the side-view
    // plausibility check reads.
    final raw = detected == null ? null : session.repair(detected);
    final below = raw == null
        ? null
        : headBelowHips(raw, minLikelihood: session.context.minLikelihood);
    final framing = FramingCheck.of(
      raw,
      exercise: exercise,
      context: session.context,
      upsideDown: _upsideDown(at, below),
    );
    CoachEvent? event;
    FrameResult? result;
    if (_stage == CoachStage.coaching && framing.upsideDown) {
      _stage = CoachStage.paused;
      _runStart = null;
      session.breakContinuity();
      event = CoachEvent.paused;
    } else if (_stage == CoachStage.coaching) {
      // A frame with the head below the hips goes to the session as "not
      // measurable", like no pose: while the phone turns, the window still
      // says upright for a moment, and the inverted landmarks would count
      // a phantom rep (developer's decision, 3 Dec).
      result = session.addFrame(
        (below == true ? null : raw) ??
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
    final target = switch (result?.smoothed) {
      final smoothed? => targetGuide(exercise, session.context, smoothed),
      null => null,
    };
    // Paused or not processed: the tracker is not fed, and a pause sends the
    // counter back to waiting, which arms it again for the next rep.
    final hit = result != null && _hits.update(target, result.phase);
    return CoachUpdate(
      stage: _stage,
      framing: framing,
      event: event,
      result: result,
      target: target,
      targetHit: hit,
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

  /// Nothing was done: no rep and no hold time. The set summary and
  /// [CompletedSet.isEmpty] use this one rule (polish, 10 Dec).
  bool get nothingDone => reps.isEmpty && held == Duration.zero;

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
