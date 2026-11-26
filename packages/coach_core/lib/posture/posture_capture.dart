import 'dart:math' as math;

import '../coaching/measurement.dart';
import '../pose/pose_frame.dart';
import 'posture_measures.dart';

/// Summary of one measure's per-frame values over a capture.
///
/// The capture's value is the [median] of the measurable frames, which
/// ignores the odd outlier frame. [sd] is the spread between frames: how
/// still the person stood plus landmark jitter.
final class CaptureSummary {
  const CaptureSummary._({
    required this.frames,
    required this.measurable,
    required this.median,
    required this.sd,
  });

  /// Summarises [values], one per frame, `null` where not measurable.
  factory CaptureSummary.of(Iterable<double?> values) {
    final all = values.toList();
    final ok = all.whereType<double>().toList()..sort();
    final usable =
        ok.length >= minMeasurableFrames && ok.length * 2 >= all.length;
    if (!usable) {
      return CaptureSummary._(
        frames: all.length,
        measurable: ok.length,
        median: null,
        sd: null,
      );
    }
    final mid = ok.length ~/ 2;
    final median = ok.length.isOdd ? ok[mid] : (ok[mid - 1] + ok[mid]) / 2;
    return CaptureSummary._(
      frames: all.length,
      measurable: ok.length,
      median: median,
      sd: _sampleSd(ok),
    );
  }

  /// Fewest measurable frames for a usable capture; at least half the
  /// frames must also be measurable.
  ///
  /// Spike engineering choice, not a clinical threshold: about 0.4 s of
  /// frames at the 23–30 fps measured on the iPhone.
  static const int minMeasurableFrames = 10;

  /// Frames seen during the capture, including frames with no pose.
  final int frames;

  /// Frames where the measure could be read.
  final int measurable;

  /// The capture's value, or `null` if too few frames were measurable.
  final double? median;

  /// Sample standard deviation between measurable frames, or `null` when
  /// [median] is.
  final double? sd;

  bool get usable => median != null;
}

/// The result of one posture capture.
final class PostureCaptureResult {
  const PostureCaptureResult({
    required this.headAngle,
    required this.shoulderAheadOfHip,
  });

  /// See [headAngle] in `posture_measures.dart`.
  final CaptureSummary headAngle;

  /// See [shoulderAheadOfHip] in `posture_measures.dart`.
  final CaptureSummary shoulderAheadOfHip;
}

/// Collects posture measurements over a fixed time, judged by frame
/// timestamps rather than the wall clock.
///
/// The capture starts at the first frame added. A frame whose timestamp is
/// [duration] or more after that ends the capture and is not included.
/// Frames are expected to be smoothed already (the pipeline's EMA).
final class PostureCapture {
  PostureCapture({
    required this.context,
    this.duration = const Duration(seconds: 3),
  }) {
    if (duration <= Duration.zero) {
      throw ArgumentError.value(duration, 'duration', 'must be positive');
    }
  }

  final MeasureContext context;
  final Duration duration;

  Duration? _start;
  bool _complete = false;
  final _head = <double?>[];
  final _shoulder = <double?>[];

  bool get isComplete => _complete;

  /// Adds the detector result at [at]; [frame] is `null` when no pose was
  /// found, which counts as an unmeasurable frame. Returns [isComplete].
  /// Frames after completion, or earlier than the first, are ignored.
  bool add(Duration at, PoseFrame? frame) {
    if (_complete) return true;
    final start = _start ??= at;
    if (at < start) return false;
    if (at - start >= duration) {
      _complete = true;
      return true;
    }
    _head.add(frame == null ? null : headAngle(frame, context));
    _shoulder.add(frame == null ? null : shoulderAheadOfHip(frame, context));
    return false;
  }

  /// The summary of the frames added so far.
  PostureCaptureResult result() => PostureCaptureResult(
    headAngle: CaptureSummary.of(_head),
    shoulderAheadOfHip: CaptureSummary.of(_shoulder),
  );
}

/// Repeatability of one measure across repeated captures of one person.
///
/// [sd] across captures estimates the standard error of measurement (SEM)
/// for this person and set-up, and [mdc95] is the minimal detectable change
/// at 95% confidence, `1.96 × √2 × SEM` (Weir, 2005, J Strength Cond Res
/// 19(1)): a change between two checks smaller than this cannot be told
/// apart from measurement noise.
final class RepeatabilitySummary {
  const RepeatabilitySummary._({
    required this.n,
    required this.mean,
    required this.sd,
    required this.min,
    required this.max,
  });

  /// `null` for fewer than two values.
  static RepeatabilitySummary? of(Iterable<double> values) {
    final v = values.toList();
    if (v.length < 2) return null;
    return RepeatabilitySummary._(
      n: v.length,
      mean: v.reduce((a, b) => a + b) / v.length,
      sd: _sampleSd(v),
      min: v.reduce(math.min),
      max: v.reduce(math.max),
    );
  }

  final int n;
  final double mean;

  /// Sample standard deviation across captures.
  final double sd;
  final double min;
  final double max;

  double get range => max - min;

  double get mdc95 => 1.96 * math.sqrt2 * sd;
}

/// Sample standard deviation (n - 1); 0 for a single value.
double _sampleSd(List<double> v) {
  if (v.length < 2) return 0;
  final mean = v.reduce((a, b) => a + b) / v.length;
  final ss = v.fold<double>(0, (s, x) => s + (x - mean) * (x - mean));
  return math.sqrt(ss / (v.length - 1));
}

/// One posture check: several captures, the person stepping out of the
/// picture between them, averaged into one reading (D31). Averaging
/// reduces the variation in how the person stands each time; it does not
/// reduce anything shared by the captures, such as the phone's placement.
final class PostureCheck {
  PostureCheck(List<PostureCaptureResult> captures)
    : captures = List.unmodifiable(captures) {
    if (captures.isEmpty) {
      throw ArgumentError.value(captures, 'captures', 'must not be empty');
    }
  }

  final List<PostureCaptureResult> captures;

  /// Mean of the captures' head angle medians, or `null` unless every
  /// capture is usable: a check averaged over fewer captures would be
  /// noisier than the others, so it is not mixed in.
  double? get headAngle => _mean((c) => c.headAngle);

  /// As [headAngle], for shoulder ahead of hip.
  double? get shoulderAheadOfHip => _mean((c) => c.shoulderAheadOfHip);

  /// How many captures gave a head angle. Shoulder ahead of hip can still
  /// be missing when this equals the number of captures.
  int get usableCaptures => captures.where((c) => c.headAngle.usable).length;

  double? _mean(CaptureSummary Function(PostureCaptureResult) of) {
    final values = [for (final c in captures) of(c).median];
    if (values.any((v) => v == null)) return null;
    return values.fold<double>(0, (s, v) => s + v!) / values.length;
  }
}
