import 'dart:async';
import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/pose/live_pose_source.dart';
import '../../platform/pose/pose_source.dart';
import '../../platform/speech/speaker.dart';
import '../onboarding/onboarding_controller.dart';
import 'coaching_providers.dart';

/// What to coach: the exercise, the side facing the camera (side views
/// only; `null` uses the side the exercise data names), optionally the reps
/// or held seconds after which the exercise ends by itself, and whether
/// the dosage is per side ([perSide]: the other side follows, self-paced
/// and not tracked, D29), and which set of the run this is ([setNumber],
/// from 1; M9). Each set has its own controller and camera source. A set
/// after the first skips the setup step and turns the camera on as soon as
/// the exercise data has loaded: the user set up for set 1, and the framing
/// check runs again. [runKey] tells apart the sets of two routine steps
/// of the same exercise (R3); null outside a routine.
typedef CoachingArgs = ({
  String exerciseId,
  Side? nearSide,
  int? targetReps,
  int? targetHoldSeconds,
  bool perSide,
  int setNumber,
  Object? runKey,
});

/// The steps of one coached exercise.
enum CoachingStep {
  /// How the camera is used (ON-3), before anything can ask for camera
  /// access. Only until the user has seen it once (D28).
  cameraPrivacy,

  /// Placement guidance (PP-1); the camera is off.
  setup,

  /// Camera on: framing check, then coaching.
  live,

  /// A per-side exercise's other side (D29): camera off, self-paced; the
  /// user taps Done or Skip.
  otherSide,

  /// End-of-exercise summary (FC-7).
  summary,
}

/// What the framing check asks the person to fix. [upsideDown]: the phone
/// is held with the camera at the bottom (head below the hips, M1).
enum FramingProblem { none, notInFrame, wrongSide, upsideDown }

/// Display settings (not clinical, provisional).
abstract final class CoachingUi {
  /// How long a cue's text and joint highlight stay on screen (FC-4).
  static const cueShownFor = Duration(milliseconds: 2500);

  /// How long a framing problem must last before it is spoken, and the
  /// minimum time between two spoken framing prompts.
  static const promptAfter = Duration(seconds: 2);
  static const promptEvery = Duration(seconds: 8);
}

/// Everything the coaching screen shows, except the per-frame skeleton and
/// highlight, which go through [CoachingController.latestFrame] and
/// [CoachingController.highlight] so they repaint without rebuilding.
@immutable
class CoachingState {
  const CoachingState({
    this.step = CoachingStep.setup,
    this.exercise,
    this.nearSide,
    this.error,
    this.cameraDenied = false,
    this.stage = CoachStage.framing,
    this.problem = FramingProblem.none,
    this.missing = const {},
    this.phase = MovementPhase.waiting,
    this.repCount = 0,
    this.heldSeconds = 0,
    this.cueText,
    this.processedFps,
    this.summary,
    this.performance,
    this.otherSide,
  });

  final CoachingStep step;

  /// `null` until the exercise data has loaded.
  final ExerciseDefinition? exercise;

  /// The side facing the camera (side views only), known once [exercise]
  /// has loaded.
  final Side? nearSide;

  /// A load or camera error to show instead of the flow.
  final String? error;

  /// Camera access is off for this app (ON-4). The live step shows how to
  /// turn it on instead of the preview.
  final bool cameraDenied;

  final CoachStage stage;
  final FramingProblem problem;

  /// Required joints the camera cannot see right now.
  final Set<Joint> missing;

  final MovementPhase phase;
  final int repCount;
  final int heldSeconds;

  /// The cue on screen, or `null`.
  final String? cueText;

  /// Detector results in the last whole second (development readout).
  final int? processedFps;

  final ExerciseSummary? summary;

  /// Frame-rate report for the coaching stage (NF-1); aggregates only.
  final String? performance;

  /// The uncoached side of a per-side exercise, once the user tapped Done
  /// or Skip (D29). Never measured.
  final SelfReportedSide? otherSide;

  CoachingState copyWith({
    CoachingStep? step,
    ExerciseDefinition? exercise,
    Side? nearSide,
    String? Function()? error,
    bool? cameraDenied,
    CoachStage? stage,
    FramingProblem? problem,
    Set<Joint>? missing,
    MovementPhase? phase,
    int? repCount,
    int? heldSeconds,
    String? Function()? cueText,
    int? processedFps,
    ExerciseSummary? summary,
    String? performance,
    SelfReportedSide? otherSide,
  }) => CoachingState(
    step: step ?? this.step,
    exercise: exercise ?? this.exercise,
    nearSide: nearSide ?? this.nearSide,
    error: error == null ? this.error : error(),
    cameraDenied: cameraDenied ?? this.cameraDenied,
    stage: stage ?? this.stage,
    problem: problem ?? this.problem,
    missing: missing ?? this.missing,
    phase: phase ?? this.phase,
    repCount: repCount ?? this.repCount,
    heldSeconds: heldSeconds ?? this.heldSeconds,
    cueText: cueText == null ? this.cueText : cueText(),
    processedFps: processedFps ?? this.processedFps,
    summary: summary ?? this.summary,
    performance: performance ?? this.performance,
    otherSide: otherSide ?? this.otherSide,
  );

  @override
  bool operator ==(Object other) =>
      other is CoachingState &&
      other.step == step &&
      other.exercise == exercise &&
      other.nearSide == nearSide &&
      other.error == error &&
      other.cameraDenied == cameraDenied &&
      other.stage == stage &&
      other.problem == problem &&
      setEquals(other.missing, missing) &&
      other.phase == phase &&
      other.repCount == repCount &&
      other.heldSeconds == heldSeconds &&
      other.cueText == cueText &&
      other.processedFps == processedFps &&
      other.summary == summary &&
      other.performance == performance &&
      other.otherSide == otherSide;

  @override
  int get hashCode => Object.hash(
    step,
    exercise,
    nearSide,
    error,
    cameraDenied,
    stage,
    problem,
    Object.hashAllUnordered(missing),
    phase,
    repCount,
    heldSeconds,
    cueText,
    processedFps,
    summary,
    performance,
    otherSide,
  );
}

final coachingControllerProvider = NotifierProvider.autoDispose
    .family<CoachingController, CoachingState, CoachingArgs>(
      CoachingController.new,
    );

/// Runs one exercise: feeds the live pose stream into a [LiveCoach] and
/// turns its results into screen state and speech. The coaching decisions
/// themselves (framing, reps, rules, cue spacing) are made in `coach_core`.
///
/// Frames and landmarks are shown and then dropped; only counts, flags and
/// frame-rate aggregates are kept, in memory (NF-4).
class CoachingController extends Notifier<CoachingState> {
  CoachingController(this.args);

  final CoachingArgs args;

  /// The latest raw frame, for the overlay. `null` while no pose.
  final ValueNotifier<PoseFrame?> latestFrame = ValueNotifier(null);

  /// Joints the current cue points at (FC-4).
  final ValueNotifier<Set<Joint>> highlight = ValueNotifier(const {});

  /// The good-rep target to draw this frame (D42, M4), measured on the same
  /// smoothed frame and context as the coach, so its `reached` agrees with
  /// the depth cue. `null` when there is nothing to draw: outside the
  /// coaching stage (no smoothed frame), a hold, or not measurable.
  final ValueNotifier<TargetGuide?> targetOverlay = ValueNotifier(null);

  late final PoseSource _source;
  late final Speaker _speaker;
  StreamSubscription<PipelineEvent>? _sub;
  LiveCoach? _coach;

  Duration? _cueUntil;
  Duration? _problemSince;
  FramingProblem _problemSpokenFor = FramingProblem.none;
  Duration? _lastPromptAt;

  // Aggregates for the NF-1 re-check, coaching stage only.
  PoseStreamStats _stats = PoseStreamStats(trackedJoints: const []);
  final List<int> _coachMicros = [];
  int _windowCount = 0;
  Duration? _windowStart;

  // O2 timing log (NF-1, NF-2): recording builds only, where
  // [timingLogSinkProvider] is set. All times on [_timingClock].
  TimingLogSink? _timingSink;
  TimingRecorder? _timing;
  final _timingClock = Stopwatch();

  /// The frame being handled: when the app received its pose, and when
  /// the camera delivered it (received time minus the pipeline's own
  /// capture-to-result time).
  Duration _frameReceivedAt = Duration.zero;
  Duration _frameCapturedAt = Duration.zero;

  /// What the end-of-set speech in [finish] is for, when the last rep
  /// reached the target.
  ({SpeechKind kind, int? rep})? _finishSpeech;

  bool get previewMirrored => _source.facing == CameraFacing.front;

  Widget buildPreview({Widget? overlay}) =>
      _source.buildPreview(overlay: overlay);

  @override
  CoachingState build() {
    _source = ref.read(poseSourceFactoryProvider)();
    _speaker = ref.read(speakerFactoryProvider)();
    _startTimingLog();
    _sub = _source.events.listen(_onEvent);
    ref.onDispose(() {
      _saveTimingLog();
      unawaited(_sub?.cancel());
      unawaited(_source.dispose());
      unawaited(_speaker.dispose());
      latestFrame.dispose();
      highlight.dispose();
      targetOverlay.dispose();
    });
    unawaited(_load());
    // ON-3, D28: the camera-privacy explanation comes before the setup step,
    // and so before the camera permission request in [startLive].
    final privacySeen = ref
        .read(onboardingControllerProvider)
        .record
        .privacyAcknowledged;
    return CoachingState(
      step: privacySeen ? CoachingStep.setup : CoachingStep.cameraPrivacy,
    );
  }

  void _startTimingLog() {
    final sink = _timingSink = ref.read(timingLogSinkProvider);
    if (sink == null) return;
    _timingClock.start();
    final timing = _timing = TimingRecorder(
      exerciseId: args.exerciseId,
      startedAt: DateTime.now(),
      buildMode: kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug',
    );
    if (_speaker case final SpeechStartReporter reporter) {
      reporter.onSpeechStart = (text) =>
          timing.speechStarted(text, _timingClock.elapsed);
    }
  }

  /// Saves the timing log when the screen closes, so speech that starts
  /// after the set ended ("8. Done.") is in it. Aggregates only (NF-4).
  void _saveTimingLog() {
    final timing = _timing, sink = _timingSink;
    if (_speaker case final SpeechStartReporter reporter) {
      reporter.onSpeechStart = null;
    }
    if (timing == null || sink == null || timing.isEmpty) return;
    unawaited(
      sink
          .save(timing.fileName, jsonEncode(timing.toJson()))
          .catchError((Object e) => debugPrint('Timing log not saved: $e')),
    );
  }

  void _timeSpeech(
    SpeechKind kind,
    String text, {
    int? rep,
    bool last = false,
  }) => _timing?.speechRequested(
    SpeechTiming(
      kind: kind,
      text: text,
      rep: rep,
      lastRep: last,
      capturedAt: _frameCapturedAt,
      decidedAt: _frameReceivedAt,
    ),
  );

  /// Leaves the camera-privacy step for the setup step, and stores that the
  /// user has seen it so it is not shown again.
  Future<void> acknowledgeCameraPrivacy() async {
    if (state.step != CoachingStep.cameraPrivacy) return;
    state = state.copyWith(step: CoachingStep.setup);
    await ref.read(onboardingControllerProvider.notifier).acknowledgePrivacy();
  }

  Future<void> _load() async {
    try {
      final table = await ref.read(exerciseTableProvider.future);
      if (!ref.mounted) return;
      final exercise = table.exercises[args.exerciseId];
      if (exercise == null) {
        throw FormatException('No coaching data for "${args.exerciseId}"');
      }
      final nearSide = exercise.needsNearSide
          ? args.nearSide ?? exercise.setup.nearSide
          : null;
      if (exercise.needsNearSide && nearSide == null) {
        throw ArgumentError('${exercise.id} needs the side facing the camera');
      }
      state = state.copyWith(exercise: exercise, nearSide: nearSide);
      if (args.setNumber > 1) unawaited(startLive());
    } on Object catch (e) {
      if (ref.mounted) {
        state = state.copyWith(error: () => 'Could not load the exercise: $e');
      }
    }
  }

  /// Leaves the setup step: turns the camera on and waits for the person to
  /// be in frame (PP-2). Front camera only (D14).
  ///
  /// After [pauseForRun] the set's coach is kept, so the reps so far stay
  /// and counting carries on once the person is back in frame.
  Future<void> startLive() async {
    final exercise = state.exercise;
    if (exercise == null || state.step != CoachingStep.setup) return;
    _timing?.cameraStartRequested(_timingClock.elapsed, trigger: 'setup');
    _coach ??= LiveCoach(exercise: exercise, nearSide: state.nearSide);
    state = state.copyWith(step: CoachingStep.live);
    await _startCameraAndGreet();
  }

  /// The routine run was paused (R3: the pause sheet, or leaving the app).
  /// During the live step: the camera stops, coaching is interrupted as
  /// when the app goes to the background, and the set goes back to its
  /// setup step, so resuming re-runs setup before counting again. The reps
  /// so far are kept. Elsewhere the camera is already off: nothing to do.
  Future<void> pauseForRun() async {
    if (state.step != CoachingStep.live) return;
    _cueUntil = null;
    _problemSince = null;
    highlight.value = const {};
    targetOverlay.value = null;
    latestFrame.value = null;
    _coach?.interrupt();
    state = state.copyWith(
      step: CoachingStep.setup,
      stage: _coach?.stage,
      cueText: () => null,
    );
    await _source.stop();
  }

  /// Tries the camera again after access was denied (ON-4), e.g. once the
  /// person has turned it on in Settings.
  Future<void> retryCamera() async {
    if (state.step != CoachingStep.live || !state.cameraDenied) return;
    _timing?.cameraStartRequested(_timingClock.elapsed, trigger: 'retry');
    await _startCameraAndGreet();
  }

  Future<void> _startCameraAndGreet() async {
    if (await _startCamera() && ref.mounted) {
      unawaited(
        _speaker.say(
          'Get into position. I will start when I can '
          'see you.',
        ),
      );
    }
  }

  /// Starts the front camera. The first start asks for camera access
  /// (ON-4): it is requested here, when coaching first needs it, never
  /// earlier. Returns whether the camera runs.
  Future<bool> _startCamera() async {
    try {
      await _source.start(CameraFacing.front, CaptureResolution.medium);
      if (ref.mounted) {
        state = state.copyWith(error: () => null, cameraDenied: false);
      }
      return true;
    } on CameraAccessDenied {
      if (ref.mounted) state = state.copyWith(cameraDenied: true);
      return false;
    } on Exception catch (e) {
      if (ref.mounted) {
        state = state.copyWith(
          error: () =>
              'The camera could not start. Check that camera access is '
              'allowed for this app in Settings.\n\n$e',
        );
      }
      return false;
    }
  }

  /// The app went to the background: stop the camera and pause (NF-13).
  Future<void> onInterrupted() async {
    if (state.step != CoachingStep.live) return;
    _cueUntil = null;
    highlight.value = const {};
    targetOverlay.value = null;
    _coach?.interrupt();
    state = state.copyWith(stage: _coach?.stage, cueText: () => null);
    await _source.stop();
  }

  /// The app is back: restart the camera; coaching resumes once in frame.
  /// After a denial this is the moment to try again: the person may have
  /// just turned camera access on in Settings.
  Future<void> onResumed() async {
    if (state.step != CoachingStep.live) return;
    latestFrame.value = null;
    _timing?.cameraStartRequested(_timingClock.elapsed, trigger: 'resume');
    if (state.cameraDenied) {
      await _startCameraAndGreet();
    } else {
      await _startCamera();
    }
  }

  /// Ends the coached part and shows the summary (FC-7). For a per-side
  /// exercise, the other side comes first (D29): its prompt is spoken after
  /// [lead] (e.g. "8. Done."), which would otherwise be cut off.
  Future<void> finish({String? lead}) async {
    final coach = _coach;
    if (coach == null || state.step != CoachingStep.live) return;
    final report = _performanceReport();
    if (report != null) {
      // Aggregates only (NF-4).
      for (final line in report.split('\n')) {
        debugPrint(line);
      }
    }
    highlight.value = const {};
    latestFrame.value = null;
    targetOverlay.value = null;
    final otherSide = args.perSide && state.nearSide != null;
    state = state.copyWith(
      step: otherSide ? CoachingStep.otherSide : CoachingStep.summary,
      summary: coach.summary(),
      performance: report,
      cueText: () => null,
    );
    final spoken = [
      ?lead,
      if (otherSide)
        otherSidePrompt(isHold: coach.exercise.movement is HoldDefinition),
    ];
    if (spoken.isNotEmpty) {
      final text = spoken.join(' ');
      if (_finishSpeech case (:final kind, :final rep)) {
        _timeSpeech(kind, text, rep: rep, last: true);
      }
      unawaited(_speaker.say(text));
    }
    _finishSpeech = null;
    await _source.stop();
  }

  /// The user did the other side at their own pace ([done]) or skipped it
  /// (D29). Nothing about it is measured; the coached side's summary stays
  /// as it was.
  void confirmOtherSide({required bool done}) {
    final near = state.nearSide;
    if (state.step != CoachingStep.otherSide || near == null) return;
    state = state.copyWith(
      step: CoachingStep.summary,
      otherSide: SelfReportedSide(side: near.other, done: done),
    );
  }

  void _onEvent(PipelineEvent event) {
    final coach = _coach;
    if (coach == null || state.step != CoachingStep.live) return;
    final coaching = coach.stage == CoachStage.coaching;
    final timing = _timing;
    final now = timing == null ? Duration.zero : _timingClock.elapsed;
    switch (event) {
      case FrameDelivered(:final at):
        if (coaching) _stats.recordDelivered(at);
        timing?.frameDelivered(now);
      case FrameDropped():
        if (coaching) _stats.recordDropped();
        timing?.frameDropped(now);
      case FrameProcessed(:final at, :final latency, :final frame):
        if (coaching) {
          _stats.recordProcessed(at: at, latency: latency, frame: frame);
        }
        if (timing != null) {
          timing.frameProcessed(
            now,
            hasPose: frame != null,
            detectorLatency: latency,
            coaching: coaching,
          );
          _frameReceivedAt = now;
          _frameCapturedAt = now - (at - event.capturedAt);
        }
        final watch = Stopwatch()..start();
        _onFrame(coach, event.capturedAt, frame);
        if (coaching) _coachMicros.add(watch.elapsedMicroseconds);
        _tickFps(at);
    }
  }

  void _onFrame(LiveCoach coach, Duration at, PoseFrame? frame) {
    latestFrame.value = frame;
    final update = coach.addFrame(at, frame);
    targetOverlay.value = switch (update.result?.smoothed) {
      final smoothed? => targetGuide(
        coach.exercise,
        coach.session.context,
        smoothed,
      ),
      null => null,
    };
    // Upside down first: an inverted pose has every required joint, and
    // turning the phone is the fix to ask for before anything else (M1).
    final problem = update.framing.upsideDown
        ? FramingProblem.upsideDown
        : update.framing.wrongSide
        ? FramingProblem.wrongSide
        : update.framing.missing.isNotEmpty
        ? FramingProblem.notInFrame
        : FramingProblem.none;

    if (_cueUntil case final until? when at >= until) {
      _cueUntil = null;
      highlight.value = const {};
    }
    final cue = update.result?.cue;
    final rep = update.result?.completedRep;
    // Ends by itself at the prescribed reps or hold time.
    final reachedTarget = switch (coach.exercise.movement) {
      HoldDefinition() => switch (args.targetHoldSeconds) {
        final t? => coach.session.held.inSeconds >= t,
        null => false,
      },
      _ => switch (args.targetReps) {
        final t? => coach.session.repCount >= t,
        null => false,
      },
    };
    if (cue != null) {
      // FC-4: show, highlight and speak. Which cue, and when, was decided by
      // the rule evaluator (D34 for reps, FC-5 for holds). say() stops any
      // speech still playing, so two cues never overlap. On the last rep
      // the cue is spoken with "N. Done." instead (below), so that does
      // not cut it off.
      _cueUntil = at + CoachingUi.cueShownFor;
      highlight.value = cue.highlight;
      if (!reachedTarget) {
        _timeSpeech(SpeechKind.cue, cue.text, rep: rep?.number);
        unawaited(_speaker.say(cue.text));
      }
    }

    switch (update.event) {
      case CoachEvent.started:
        unawaited(_speaker.say('Start'));
      case CoachEvent.resumed:
        unawaited(_speaker.say('Carry on'));
      case CoachEvent.paused:
        _cueUntil = null;
        highlight.value = const {};
        _say(problem, at, prefix: 'Paused. ');
      case null:
        _promptIfStuck(update.stage, problem, at);
    }

    if (rep != null && cue == null && !reachedTarget) {
      // Count aloud (NF-9), but never over a correction still being spoken
      // (D34). The last rep is counted in "N. Done." instead, so it is not
      // said twice.
      _timeSpeech(SpeechKind.count, '${rep.number}', rep: rep.number);
      unawaited(_speaker.say('${rep.number}', interrupt: false));
    }

    state = state.copyWith(
      stage: update.stage,
      problem: problem,
      missing: update.framing.missing,
      phase: coach.session.phase,
      repCount: coach.session.repCount,
      heldSeconds: coach.session.held.inSeconds,
      cueText: () => _cueUntil == null ? null : (cue?.text ?? state.cueText),
    );

    if (reachedTarget) {
      // Timed only when a rep or cue decided it (a hold's "Done." is not).
      if (cue != null || rep != null) {
        _finishSpeech = (
          kind: cue != null ? SpeechKind.cue : SpeechKind.count,
          rep: rep?.number,
        );
      }
      unawaited(
        finish(
          lead: [
            if (cue != null) withoutAttentionWord(cue.text),
            rep != null ? '${rep.number}. Done.' : 'Done.',
          ].join(' '),
        ),
      );
    }
  }

  /// Speaks a framing prompt when a problem has lasted a while, outside
  /// coaching (while coaching, the pause event does it).
  void _promptIfStuck(CoachStage stage, FramingProblem problem, Duration at) {
    if (stage == CoachStage.coaching || problem == FramingProblem.none) {
      _problemSince = null;
      return;
    }
    final since = _problemSince ??= at;
    if (at - since < CoachingUi.promptAfter) return;
    final last = _lastPromptAt;
    final due = last == null || at - last >= CoachingUi.promptEvery;
    if (due ||
        (problem != _problemSpokenFor && at - last >= CoachingUi.promptAfter)) {
      _say(problem, at);
    }
  }

  void _say(FramingProblem problem, Duration at, {String prefix = ''}) {
    _lastPromptAt = at;
    _problemSpokenFor = problem;
    unawaited(_speaker.say('$prefix${framingPrompt(problem, state.nearSide)}'));
  }

  void _tickFps(Duration at) {
    _windowCount++;
    final start = _windowStart ??= at;
    if (at - start >= const Duration(seconds: 1)) {
      state = state.copyWith(processedFps: _windowCount);
      _windowCount = 0;
      _windowStart = at;
    }
  }

  String? _performanceReport() {
    final s = _stats.summary();
    if (s.processedFrames == 0) return null;
    final micros = [..._coachMicros]..sort();
    String ms(int us) => (us / 1000).toStringAsFixed(2);
    final report = [
      '=== COACHING_FPS_REPORT (coaching stage only) ===',
      'exercise: ${args.exerciseId} '
          'reps: ${_coach?.session.repCount ?? 0}',
      s.toReport(levels: const []).trimRight().split('\n').take(4).join('\n'),
      if (micros.isNotEmpty)
        'coach_ms_per_frame: p50=${ms(micros[micros.length ~/ 2])} '
            'max=${ms(micros.last)}',
      '=== END ===',
    ].join('\n');
    _stats = PoseStreamStats(trackedJoints: const []);
    _coachMicros.clear();
    return report;
  }
}

/// The words shown and spoken for the other side of a per-side exercise
/// (D29). No timer: the user decides when it is done.
/// [text] without a leading "Wait" (D34). On the last rep the set is
/// over, so there is no next rep to pause for; the problem and fix are
/// still said, before "N. Done.". Text without the word is unchanged.
String withoutAttentionWord(String text) {
  final rest = text.replaceFirst(RegExp(r'^Wait[,.]\s*'), '');
  if (rest == text || rest.isEmpty) return text;
  return rest[0].toUpperCase() + rest.substring(1);
}

String otherSidePrompt({bool isHold = false}) => isHold
    ? 'Switch sides. Hold for the same time at your own pace. This side '
          "isn't tracked. Tap Done when you finish."
    : 'Switch legs. Do the same number of reps at your own pace. This side '
          "isn't tracked. Tap Done when you finish.";

/// The words shown and spoken for a framing problem.
String framingPrompt(FramingProblem problem, Side? nearSide) =>
    switch (problem) {
      FramingProblem.none => '',
      FramingProblem.notInFrame => 'Move so the camera can see all of you.',
      FramingProblem.wrongSide =>
        'Turn so your ${nearSide?.name ?? 'other'} side faces the phone.',
      FramingProblem.upsideDown =>
        'Turn the phone so the camera is at the top.',
    };
