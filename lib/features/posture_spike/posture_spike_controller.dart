import 'dart:async';
import 'dart:io' show Platform;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/widgets.dart';

import '../../platform/pose/live_pose_source.dart';
import '../../platform/pose/pose_source.dart';
import '../../platform/speech/speaker.dart';

/// Whether the phone stayed where it was between trials, or was picked up
/// and put back. The two are summarised separately: the first shows how
/// much the person's own stance varies, the second adds the phone's tilt
/// and distance (D31).
enum PhonePlacement {
  leftInPlace('Phone left in place'),
  replaced('Phone re-placed');

  const PhonePlacement(this.label);

  final String label;
}

enum PostureSpikeStage { idle, countdown, capturing }

/// One timed capture in the repeatability spike.
final class PostureTrial {
  const PostureTrial({
    required this.number,
    required this.placement,
    required this.nearSide,
    required this.result,
    this.issues = const {},
  });

  final int number;
  final PhonePlacement placement;
  final Side nearSide;
  final PostureCaptureResult result;

  /// Why frames in the capture gave no head angle, with counts.
  final Map<PostureFrameIssue, int> issues;
}

/// A posture check in the spike: [captureCount] captures averaged (D31).
final class PostureCheckRecord {
  const PostureCheckRecord({
    required this.number,
    required this.at,
    required this.placement,
    required this.nearSide,
    required this.trialNumbers,
    required this.check,
  });

  final int number;

  /// When the check finished, device local time.
  final DateTime at;
  final PhonePlacement placement;
  final Side nearSide;

  /// The trials (in [PostureSpikeController.trials]) the check averaged.
  final List<int> trialNumbers;
  final PostureCheck check;
}

/// State for the posture check repeatability spike (D31): a countdown so
/// the person can walk into place, a 3-second capture, and a spoken result.
///
/// Only per-capture summaries are kept, in memory; frames are shown and
/// then discarded, and nothing is stored or sent (NF-4).
class PostureSpikeController extends ChangeNotifier {
  PostureSpikeController({
    required this._source,
    required this._speaker,
    this.countdownSeconds = 10,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now {
    _sub = _source.events.listen(_onEvent);
  }

  final PoseSource _source;
  final Speaker _speaker;
  final DateTime Function() _now;
  late final StreamSubscription<PipelineEvent> _sub;
  final _smoother = LandmarkSmoother();

  /// Seconds between tapping Measure and the capture starting.
  final int countdownSeconds;

  /// The latest smoothed frame, for the overlay. `null` while no pose is
  /// detected.
  final ValueNotifier<PoseFrame?> latestFrame = ValueNotifier(null);

  Side nearSide = Side.left;
  PhonePlacement placement = PhonePlacement.leftInPlace;
  PostureSpikeStage stage = PostureSpikeStage.idle;
  int secondsLeft = 0;
  String? error;

  /// Live values from [latestFrame], refreshed every frame.
  double? liveHeadAngle;
  double? liveShoulderAheadOfHip;

  /// Why the latest frame gives no head angle, or `null` if it does.
  PostureFrameIssue? liveIssue;

  /// Every finished capture, usable or not, oldest first.
  final List<PostureTrial> trials = [];

  /// Captures in one posture check (D31: three averaged pass the spike's
  /// pass mark on the pooled estimate; one does not).
  static const int checkCaptures = 3;

  /// Whether Measure runs a [checkCaptures]-capture check rather than a
  /// single capture.
  bool checkMode = false;

  /// Every finished posture check, complete or not, oldest first.
  final List<PostureCheckRecord> checks = [];

  /// Captures finished in the running check, or `null` when no check runs.
  List<PostureCaptureResult>? _checkResults;
  final List<int> _checkTrialNumbers = [];

  /// Captures finished so far in the running check (0 when none runs).
  int get checkCapturesDone => _checkResults?.length ?? 0;

  /// Whether a check is running (between its first countdown and its last
  /// capture).
  bool get checkRunning => _checkResults != null;

  Timer? _countdown;
  PostureCapture? _capture;
  final Map<PostureFrameIssue, int> _captureIssues = {};

  MeasureContext get _context =>
      MeasureContext(view: CameraView.side, nearSide: nearSide);

  bool get busy => stage != PostureSpikeStage.idle;

  /// Whether the preview mirrors the image (front camera on both platforms).
  bool get previewMirrored => _source.facing == CameraFacing.front;

  /// The live preview with [overlay] aligned on top of it.
  Widget buildPreview({Widget? overlay}) =>
      _source.buildPreview(overlay: overlay);

  Future<void> start() async {
    error = null;
    notifyListeners();
    try {
      await _source.start(CameraFacing.front, CaptureResolution.medium);
    } on Exception catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  Future<void> pause() {
    cancelTrial();
    return _source.stop();
  }

  void setNearSide(Side side) {
    if (busy || side == nearSide) return;
    nearSide = side;
    notifyListeners();
  }

  void setPlacement(PhonePlacement value) {
    if (busy || value == placement) return;
    placement = value;
    notifyListeners();
  }

  void setCheckMode(bool value) {
    if (busy || value == checkMode) return;
    checkMode = value;
    notifyListeners();
  }

  /// Starts the countdown; the capture begins when it reaches zero. In
  /// [checkMode] this starts a [checkCaptures]-capture check, and each
  /// later capture starts by itself.
  void startTrial() {
    if (busy) return;
    if (checkMode) {
      _checkResults = [];
      _checkTrialNumbers.clear();
    }
    _startCountdown(
      checkMode
          ? 'Posture check, $checkCaptures captures. Measuring in '
                '$countdownSeconds seconds. Stand side-on, relaxed, the way '
                'you normally stand.'
          : 'Measuring in $countdownSeconds seconds. '
                'Stand side-on, relaxed, the way you normally stand.',
    );
  }

  void _startCountdown(String prompt) {
    stage = PostureSpikeStage.countdown;
    secondsLeft = countdownSeconds;
    unawaited(_speaker.say(prompt));
    // One timer for the whole trial or check, created when it starts: it
    // ticks only while counting down, and later countdowns in a check reuse
    // it. A reused timer keeps its phase, so those countdowns may run up to
    // a second short; that does not matter for walking into place.
    _countdown ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    notifyListeners();
  }

  void _tick() {
    if (stage != PostureSpikeStage.countdown) return;
    secondsLeft--;
    if (secondsLeft == 3) unawaited(_speaker.say('Hold still.'));
    if (secondsLeft <= 0) {
      stage = PostureSpikeStage.capturing;
      _capture = PostureCapture(context: _context);
      _captureIssues.clear();
    }
    notifyListeners();
  }

  /// Stops the countdown or capture. A running check is abandoned: its
  /// finished captures stay in [trials], but no check is recorded.
  void cancelTrial() {
    _countdown?.cancel();
    _countdown = null;
    _capture = null;
    _checkResults = null;
    if (stage == PostureSpikeStage.idle) return;
    stage = PostureSpikeStage.idle;
    notifyListeners();
  }

  /// Deletes the last trial, unless a recorded check averaged it (a check
  /// refers to its trials by number).
  void deleteLastTrial() {
    if (busy || trials.isEmpty) return;
    final last = trials.last.number;
    if (checks.any((c) => c.trialNumbers.contains(last))) return;
    trials.removeLast();
    notifyListeners();
  }

  /// Clears every trial and every check (checks refer to trials).
  void clearTrials() {
    if (busy) return;
    trials.clear();
    checks.clear();
    notifyListeners();
  }

  /// Repeatability of the head angle across usable trials with [placement]
  /// and [side] near, or `null` with fewer than two. Sides are never pooled:
  /// each side's landmarks are a different measurement.
  RepeatabilitySummary? headSummary(PhonePlacement placement, Side side) =>
      _summary(placement, side, (r) => r.headAngle);

  /// As [headSummary], for shoulder ahead of hip.
  RepeatabilitySummary? shoulderSummary(PhonePlacement placement, Side side) =>
      _summary(placement, side, (r) => r.shoulderAheadOfHip);

  RepeatabilitySummary? _summary(
    PhonePlacement placement,
    Side side,
    CaptureSummary Function(PostureCaptureResult) of,
  ) => RepeatabilitySummary.of([
    for (final t in trials)
      if (t.placement == placement && t.nearSide == side) ?of(t.result).median,
  ]);

  void _onEvent(PipelineEvent event) {
    if (event is! FrameProcessed) return;
    final raw = event.frame;
    // Same gate as coaching (D13, CoachingSession.addFrame): a frame whose
    // depth order does not put the chosen side nearest the camera (a
    // left/right label swap, or standing the other way round) is not
    // measurable and is not smoothed.
    final plausible =
        raw != null &&
        raw.landmarks.isNotEmpty &&
        isPlausibleSideView(raw, nearSide: nearSide);
    final frame = plausible ? _smoother.smooth(raw) : null;
    latestFrame.value = frame;
    final context = _context;
    liveHeadAngle = frame == null ? null : headAngle(frame, context);
    liveShoulderAheadOfHip = frame == null
        ? null
        : shoulderAheadOfHip(frame, context);
    // A reason whenever the head angle the capture takes is missing, so
    // a capture's counts add up to its unmeasured frames. The diagnosis
    // reads the raw frame; smoothing can only move the facing gate, so a
    // frame it passes but the smoothed one fails counts as facingUnreadable.
    liveIssue = liveHeadAngle != null
        ? null
        : postureFrameIssue(raw, context) ?? PostureFrameIssue.facingUnreadable;
    final capture = _capture;
    if (capture != null) {
      final before = capture.result().headAngle.frames;
      final done = capture.add(event.capturedAt, frame);
      // Count only frames the capture actually took in.
      final taken = capture.result().headAngle.frames > before;
      if (liveIssue case final issue? when taken) {
        _captureIssues.update(issue, (n) => n + 1, ifAbsent: () => 1);
      }
      if (done) _finish(capture);
    }
    notifyListeners();
  }

  void _finish(PostureCapture capture) {
    _capture = null;
    stage = PostureSpikeStage.idle;
    // Kept only if a check goes on to its next capture.
    final timer = _countdown;
    _countdown = null;
    final result = capture.result();
    trials.add(
      PostureTrial(
        number: trials.length + 1,
        placement: placement,
        nearSide: nearSide,
        result: result,
        issues: Map.unmodifiable(_captureIssues),
      ),
    );
    final checkResults = _checkResults;
    if (checkResults != null) {
      _continueCheck(checkResults, result, timer);
    } else {
      timer?.cancel();
      final head = result.headAngle.median;
      unawaited(
        _speaker.say(
          head == null
              ? 'Could not measure. Check you are side-on and in the '
                    'picture, then try again.'
              : 'Done. Head angle ${head.round()}.',
        ),
      );
    }
    for (final line in report().split('\n')) {
      debugPrint(line);
    }
  }

  void _continueCheck(
    List<PostureCaptureResult> results,
    PostureCaptureResult result,
    Timer? timer,
  ) {
    results.add(result);
    _checkTrialNumbers.add(trials.length);
    if (results.length < checkCaptures) {
      _countdown = timer;
      _startCountdown(
        'Capture ${results.length} of $checkCaptures done. Step out of the '
        'picture, then come back and stand side-on.',
      );
      return;
    }
    timer?.cancel();
    _checkResults = null;
    final check = PostureCheck(results);
    checks.add(
      PostureCheckRecord(
        number: checks.length + 1,
        at: _now(),
        placement: placement,
        nearSide: nearSide,
        trialNumbers: List.unmodifiable(_checkTrialNumbers),
        check: check,
      ),
    );
    final head = check.headAngle;
    unawaited(
      _speaker.say(
        head == null
            ? 'Check incomplete: ${check.usableCaptures} of $checkCaptures '
                  'captures measured. Run the check again.'
            : 'Check done. Head angle ${head.round()}.',
      ),
    );
  }

  /// Plain-text report of every trial and the summaries, for copying into
  /// the spike notes.
  String report() {
    String n(double? v, [int digits = 1]) =>
        v == null ? '-' : v.toStringAsFixed(digits);
    String capture(CaptureSummary s, int digits) =>
        '${n(s.median, digits)} (sd ${n(s.sd, digits)}, '
        '${s.measurable}/${s.frames})';
    String summary(RepeatabilitySummary? s, int digits) => s == null
        ? 'fewer than 2 usable trials'
        : 'n ${s.n}  mean ${n(s.mean, digits)}  sd ${n(s.sd, digits)}  '
              'range ${n(s.range, digits)}  MDC95 ${n(s.mdc95, digits)}';
    return [
      '=== POSTURE_SPIKE_REPORT ===',
      'os: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'Per trial: median (sd between smoothed frames, measurable/frames). '
          'Frames failing the side-view depth check count as not '
          'measurable.',
      'trial | placement | near | head angle deg | shoulder ahead of hip '
          '(torso lengths)',
      for (final t in trials)
        '${t.number} | ${t.placement.name} | ${t.nearSide.name} | '
            '${capture(t.result.headAngle, 1)} | '
            '${capture(t.result.shoulderAheadOfHip, 3)}'
            '${t.issues.isEmpty ? '' : ' | not measured: ${[for (final MapEntry(:key, :value) in t.issues.entries) '${key.name} $value'].join(', ')}'}',
      for (final p in PhonePlacement.values)
        for (final s in Side.values)
          if (trials.any((t) => t.placement == p && t.nearSide == s)) ...[
            '${p.label}, ${s.name} side near:',
            '  head angle: ${summary(headSummary(p, s), 1)}',
            '  shoulder ahead of hip: ${summary(shoulderSummary(p, s), 3)}',
          ],
      if (checks.isNotEmpty) ...[
        'Posture checks ($checkCaptures captures averaged; no value unless '
            'all are measurable):',
        'check | time | placement | near | trials | head angle deg | '
            'shoulder ahead of hip',
        for (final c in checks)
          '${c.number} | ${_time(c.at)} | ${c.placement.name} | '
              '${c.nearSide.name} | ${c.trialNumbers.join(',')} | '
              '${n(c.check.headAngle, 1)} | '
              '${n(c.check.shoulderAheadOfHip, 3)}',
        for (final p in PhonePlacement.values)
          for (final s in Side.values)
            if (checks.any((c) => c.placement == p && c.nearSide == s))
              'checks, ${p.label}, ${s.name} side near: head angle '
                  '${summary(RepeatabilitySummary.of([for (final c in checks)
                    if (c.placement == p && c.nearSide == s) ?c.check.headAngle]), 1)}',
      ],
      '=== END ===',
    ].join('\n');
  }

  static String _time(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}';
  }

  @override
  void dispose() {
    _countdown?.cancel();
    unawaited(_sub.cancel());
    unawaited(_source.dispose());
    unawaited(_speaker.dispose());
    latestFrame.dispose();
    super.dispose();
  }
}
