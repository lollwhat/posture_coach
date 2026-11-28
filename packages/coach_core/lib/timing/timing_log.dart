/// Timing log for objective O2 (NF-1 frame rate, NF-2 cue latency).
///
/// The app fills a [TimingRecorder] only in developer builds (debug or the
/// recording flag, D10) and saves its JSON on the device; nothing here
/// touches files, the network or the camera. Every time is on one
/// monotonic clock the caller owns (the app uses a stopwatch started when
/// the coaching screen opens), in milliseconds.
library;

/// What a timed utterance says (D34).
enum SpeechKind {
  /// A form cue: for a rep exercise decided when the rep completes (D34);
  /// for a hold (none in v1, D26), when the rule's cool-down allows.
  cue,

  /// The rep count, said for a rep without a cue.
  count,
}

/// One camera start: from the tap (or resume) to the first camera frame
/// the app received and the first frame with a pose.
final class CameraStartTiming {
  CameraStartTiming({required this.trigger, required this.requestedAt});

  /// `setup` ("I'm set up"), `retry` (after camera access was denied) or
  /// `resume` (back from the background).
  final String trigger;
  final Duration requestedAt;
  Duration? firstFrameAt;
  Duration? firstPoseAt;

  Map<String, Object?> toJson() => {
    'trigger': trigger,
    'requestedMs': _ms(requestedAt),
    'firstFrameMs': _msOrNull(firstFrameAt),
    'firstPoseMs': _msOrNull(firstPoseAt),
  };

  static CameraStartTiming fromJson(Map<String, Object?> json) =>
      CameraStartTiming(
          trigger: json['trigger']! as String,
          requestedAt: _dur(json['requestedMs'])!,
        )
        ..firstFrameAt = _dur(json['firstFrameMs'])
        ..firstPoseAt = _dur(json['firstPoseMs']);
}

/// One utterance asked of the speech engine.
final class SpeechTiming {
  SpeechTiming({
    required this.kind,
    required this.text,
    required this.capturedAt,
    required this.decidedAt,
    this.rep,
    this.lastRep = false,
    this.startedAt,
  });

  final SpeechKind kind;

  /// Exactly what was passed to the speech engine.
  final String text;

  /// When the camera frame that completed the rep reached the app (the
  /// image stream callback), so [startedAt] minus this includes the
  /// detector's time. Time from the sensor to the app is not included.
  final Duration capturedAt;

  /// When the app received that frame's pose and the rep engine decided
  /// the rep (and its cue, D34).
  final Duration decidedAt;

  final int? rep;

  /// Spoken with "N. Done." at the end of the set.
  final bool lastRep;

  /// When the speech engine reported it started speaking; `null` if it
  /// never did (dropped because something else was playing, or cut off by
  /// a later utterance before it began).
  Duration? startedAt;

  Duration? get captureToStart =>
      startedAt == null ? null : startedAt! - capturedAt;
  Duration? get decisionToStart =>
      startedAt == null ? null : startedAt! - decidedAt;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'text': text,
    'rep': rep,
    'lastRep': lastRep,
    'capturedMs': _ms(capturedAt),
    'decidedMs': _ms(decidedAt),
    'startedMs': _msOrNull(startedAt),
  };

  static SpeechTiming fromJson(Map<String, Object?> json) => SpeechTiming(
    kind: SpeechKind.values.byName(json['kind']! as String),
    text: json['text']! as String,
    rep: json['rep'] as int?,
    lastRep: json['lastRep'] as bool? ?? false,
    capturedAt: _dur(json['capturedMs'])!,
    decidedAt: _dur(json['decidedMs'])!,
    startedAt: _dur(json['startedMs']),
  );
}

/// Frame counts in one whole second of the run, counted from the first
/// camera frame.
final class FrameSecond {
  FrameSecond(this.second);

  final int second;
  int delivered = 0;
  int processed = 0;
  int withPose = 0;

  /// Frames dropped by the busy flag (the detector was still working).
  int dropped = 0;

  /// Whether any processed frame in this second was in the coaching stage
  /// (after the framing check passed).
  bool coaching = false;

  /// Sum of detector latencies, for the mean.
  Duration detector = Duration.zero;

  Map<String, Object?> toJson() => {
    's': second,
    'delivered': delivered,
    'processed': processed,
    'withPose': withPose,
    'dropped': dropped,
    'coaching': coaching,
    'detectorMs': _ms(detector),
  };

  static FrameSecond fromJson(Map<String, Object?> json) =>
      FrameSecond(json['s']! as int)
        ..delivered = json['delivered']! as int
        ..processed = json['processed']! as int
        ..withPose = json['withPose']! as int
        ..dropped = json['dropped']! as int
        ..coaching = json['coaching'] as bool? ?? false
        ..detector = _dur(json['detectorMs']) ?? Duration.zero;
}

/// The JSON format name, so the summary tool refuses other files.
const timingLogFormat = 'posture-coach-o2-timing';
const timingLogVersion = 1;

/// Collects O2 timings for one coached exercise (one coaching screen).
/// Aggregates per second and per utterance only: no landmarks or images
/// (NF-4, D10).
final class TimingRecorder {
  TimingRecorder({
    required this.exerciseId,
    required this.startedAt,
    this.buildMode = 'unknown',
  });

  final String exerciseId;

  /// Wall-clock time the screen opened, for the file name and header.
  final DateTime startedAt;

  /// `debug`, `profile` or `release`; only profile timings count for O2.
  final String buildMode;

  final List<CameraStartTiming> cameraStarts = [];
  final List<SpeechTiming> speech = [];
  final Map<int, FrameSecond> _seconds = {};
  Duration? _firstFrameAt;
  FrameSecond? _lastDelivered;

  /// Nothing was recorded (the camera never started).
  bool get isEmpty => cameraStarts.isEmpty && speech.isEmpty;

  List<FrameSecond> get seconds =>
      _seconds.values.toList()..sort((a, b) => a.second - b.second);

  /// A camera start. A `resume` while the previous start has had no frame
  /// yet is part of that start, not a new one: on the first start the iOS
  /// permission prompt makes the app inactive and then resumed, and the
  /// wait for the person's answer belongs to the first start.
  void cameraStartRequested(Duration at, {required String trigger}) {
    final last = cameraStarts.lastOrNull;
    if (trigger == 'resume' && last != null && last.firstFrameAt == null) {
      return;
    }
    cameraStarts.add(CameraStartTiming(trigger: trigger, requestedAt: at));
  }

  FrameSecond _second(Duration at) {
    final first = _firstFrameAt ??= at;
    final s = (at - first).inMicroseconds ~/ Duration.microsecondsPerSecond;
    return _seconds.putIfAbsent(s, () => FrameSecond(s));
  }

  void frameDelivered(Duration at) {
    final start = cameraStarts.lastOrNull;
    if (start != null && start.firstFrameAt == null) start.firstFrameAt = at;
    final s = _second(at);
    s.delivered++;
    _lastDelivered = s;
  }

  /// A frame dropped by the busy flag. It belongs to the second of the
  /// delivery just before it (the pipeline reports a drop right after the
  /// frame arrives, without a time of its own).
  void frameDropped(Duration at) => (_lastDelivered ?? _second(at)).dropped++;

  void frameProcessed(
    Duration at, {
    required bool hasPose,
    required Duration detectorLatency,
    required bool coaching,
  }) {
    final start = cameraStarts.lastOrNull;
    if (hasPose && start != null && start.firstPoseAt == null) {
      start.firstPoseAt = at;
    }
    final s = _second(at);
    s.processed++;
    s.detector += detectorLatency;
    if (hasPose) s.withPose++;
    if (coaching) s.coaching = true;
  }

  void speechRequested(SpeechTiming timing) => speech.add(timing);

  /// The speech engine started speaking [text] at [at]. Matched to the
  /// latest utterance with that text not started yet; an engine start for
  /// text the recorder was not told about (e.g. "Start") is ignored.
  void speechStarted(String text, Duration at) {
    for (final s in speech.reversed) {
      if (s.text == text && s.startedAt == null) {
        s.startedAt = at;
        return;
      }
    }
  }

  Map<String, Object?> toJson() => {
    'format': timingLogFormat,
    'version': timingLogVersion,
    'exercise': exerciseId,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'buildMode': buildMode,
    'clock':
        'milliseconds on one monotonic clock started when the coaching '
        'screen opened',
    'cameraStarts': [for (final c in cameraStarts) c.toJson()],
    'speech': [for (final s in speech) s.toJson()],
    'frames': [for (final s in seconds) s.toJson()],
  };

  /// A file name for this log, e.g.
  /// `timing_wall_slide_20261128T093000Z.json`.
  String get fileName {
    final stamp = startedAt
        .toUtc()
        .toIso8601String()
        .replaceAll(RegExp(r'[-:]'), '')
        .replaceFirst(RegExp(r'\.\d+'), '');
    return 'timing_${exerciseId}_$stamp.json';
  }
}

/// A saved timing log, read back for the summary tool.
final class TimingLog {
  TimingLog({
    required this.exerciseId,
    required this.startedAt,
    required this.buildMode,
    required this.cameraStarts,
    required this.speech,
    required this.seconds,
    this.device,
    this.source,
  });

  /// Throws [FormatException] for a file that is not a timing log.
  factory TimingLog.fromJson(Map<String, Object?> json, {String? source}) {
    if (json['format'] != timingLogFormat) {
      throw FormatException('not a timing log (format ${json['format']})');
    }
    if (json['version'] != timingLogVersion) {
      throw FormatException(
        'unsupported timing log version '
        '${json['version']}',
      );
    }
    List<Map<String, Object?>> list(String key) =>
        (json[key]! as List).cast<Map<String, Object?>>();
    return TimingLog(
      exerciseId: json['exercise']! as String,
      startedAt: DateTime.parse(json['startedAt']! as String),
      buildMode: json['buildMode'] as String? ?? 'unknown',
      cameraStarts: [
        for (final c in list('cameraStarts')) CameraStartTiming.fromJson(c),
      ],
      speech: [for (final s in list('speech')) SpeechTiming.fromJson(s)],
      seconds: [for (final f in list('frames')) FrameSecond.fromJson(f)]
        ..sort((a, b) => a.second - b.second),
      device: switch ((json['device'], json['os'])) {
        (final String d, final String os) => '$d, $os',
        _ => null,
      },
      source: source,
    );
  }

  factory TimingLog.of(TimingRecorder r) => TimingLog(
    exerciseId: r.exerciseId,
    startedAt: r.startedAt,
    buildMode: r.buildMode,
    cameraStarts: r.cameraStarts,
    speech: r.speech,
    seconds: r.seconds,
  );

  final String exerciseId;
  final DateTime startedAt;
  final String buildMode;
  final List<CameraStartTiming> cameraStarts;
  final List<SpeechTiming> speech;
  final List<FrameSecond> seconds;

  /// Device model and OS, added by the app when it saves the log.
  final String? device;

  /// Where it was read from, for reports.
  final String? source;
}

double _ms(Duration d) => d.inMicroseconds / 1000;
double? _msOrNull(Duration? d) => d == null ? null : _ms(d);
Duration? _dur(Object? ms) =>
    ms == null ? null : Duration(microseconds: ((ms as num) * 1000).round());
