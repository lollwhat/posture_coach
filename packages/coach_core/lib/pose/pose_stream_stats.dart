import 'dart:math' as math;

import 'joint.dart';
import 'pose_frame.dart';

/// Aggregate metrics for a live pose stream: processing rate, detector
/// latency and landmark visibility.
///
/// Holds only aggregates (counters, likelihood histograms and per-frame
/// timings), never landmark positions, so a measurement session never keeps a
/// landmark stream (NF-4). Used by the Increment 1 pose spike to measure
/// NF-1/O2 and the likelihood distributions that PP-2 thresholds will be
/// chosen from.
final class PoseStreamStats {
  PoseStreamStats({required Iterable<Joint> trackedJoints})
    : trackedJoints = List.unmodifiable(trackedJoints),
      _jointBins = {
        for (final j in trackedJoints) j: List.filled(histogramBins, 0),
      };

  /// Number of equal-width likelihood bins over `[0, 1]`.
  static const int histogramBins = 20;

  /// The joints whose likelihood is tracked (e.g. the joints an exercise
  /// needs).
  final List<Joint> trackedJoints;

  final Map<Joint, List<int>> _jointBins;

  /// Histogram of the lowest tracked-joint likelihood per frame, i.e. how
  /// often *all* tracked joints clear a level at once.
  final List<int> _minBins = List.filled(histogramBins, 0);

  final List<Duration> _processedAt = [];
  final List<Duration> _latencies = [];
  int _delivered = 0;
  int _dropped = 0;
  int _framesWithPose = 0;
  Duration? _firstDelivered;
  Duration? _lastDelivered;

  /// A camera frame arrived at [at] (whether or not it is processed).
  void recordDelivered(Duration at) {
    _delivered++;
    _firstDelivered ??= at;
    _lastDelivered = at;
  }

  /// A camera frame was dropped because the detector was busy.
  void recordDropped() => _dropped++;

  /// The detector finished a frame at [at], taking [latency]. [frame] is
  /// `null` when no pose was detected; such frames count as "not visible"
  /// for every tracked joint.
  void recordProcessed({
    required Duration at,
    required Duration latency,
    PoseFrame? frame,
  }) {
    _processedAt.add(at);
    _latencies.add(latency);
    if (frame == null) return;
    _framesWithPose++;
    var minLikelihood = 1.0;
    for (final joint in trackedJoints) {
      // A missing or non-finite landmark counts as likelihood 0.
      final raw = frame.landmarks[joint]?.likelihood ?? 0;
      final l = raw.isFinite ? raw.clamp(0.0, 1.0) : 0.0;
      _jointBins[joint]![_bin(l)]++;
      minLikelihood = math.min(minLikelihood, l);
    }
    if (trackedJoints.isNotEmpty) _minBins[_bin(minLikelihood)]++;
  }

  static int _bin(double l) =>
      math.min((l * histogramBins).floor(), histogramBins - 1);

  PoseStreamSummary summary() {
    final duration = (_lastDelivered != null && _firstDelivered != null)
        ? _lastDelivered! - _firstDelivered!
        : Duration.zero;
    final sortedLatency = [..._latencies]..sort();
    return PoseStreamSummary(
      duration: duration,
      deliveredFrames: _delivered,
      droppedFrames: _dropped,
      processedFrames: _processedAt.length,
      framesWithPose: _framesWithPose,
      windowFps: _windowFps(),
      latencyP50: _percentile(sortedLatency, 0.5),
      latencyP95: _percentile(sortedLatency, 0.95),
      latencyMax: sortedLatency.isEmpty ? null : sortedLatency.last,
      jointHistograms: {
        for (final MapEntry(:key, :value) in _jointBins.entries)
          key: List.unmodifiable(value),
      },
      allTrackedHistogram: List.unmodifiable(_minBins),
    );
  }

  /// Processed frames counted in consecutive whole 1-second windows from the
  /// first processed frame. The trailing partial window is excluded.
  /// Timestamps should be non-decreasing; any earlier than the first one are
  /// left out of the windows rather than throwing.
  List<int> _windowFps() {
    if (_processedAt.isEmpty) return const [];
    final start = _processedAt.first;
    final counts = <int>[];
    for (final t in _processedAt) {
      if (t < start) continue;
      final i = (t - start).inMicroseconds ~/ Duration.microsecondsPerSecond;
      while (counts.length <= i) {
        counts.add(0);
      }
      counts[i]++;
    }
    counts.removeLast();
    return List.unmodifiable(counts);
  }
}

/// Nearest-rank percentile of an ascending list, or `null` if empty.
T? _percentile<T>(List<T> sorted, double p) {
  if (sorted.isEmpty) return null;
  final rank = (p * sorted.length).ceil().clamp(1, sorted.length);
  return sorted[rank - 1];
}

/// A snapshot of [PoseStreamStats].
final class PoseStreamSummary {
  const PoseStreamSummary({
    required this.duration,
    required this.deliveredFrames,
    required this.droppedFrames,
    required this.processedFrames,
    required this.framesWithPose,
    required this.windowFps,
    required this.latencyP50,
    required this.latencyP95,
    required this.latencyMax,
    required this.jointHistograms,
    required this.allTrackedHistogram,
  });

  /// Time between the first and last delivered camera frame.
  final Duration duration;
  final int deliveredFrames;
  final int droppedFrames;
  final int processedFrames;
  final int framesWithPose;

  /// Processed frames in each whole 1-second window.
  final List<int> windowFps;

  final Duration? latencyP50;
  final Duration? latencyP95;
  final Duration? latencyMax;

  /// Per tracked joint, counts of processed-with-pose frames in each of
  /// [PoseStreamStats.histogramBins] likelihood bins.
  final Map<Joint, List<int>> jointHistograms;

  /// Counts of frames by their lowest tracked-joint likelihood.
  final List<int> allTrackedHistogram;

  /// Mean processed frames per second over [duration], or `null` if the
  /// session is too short to measure.
  double? get meanFps => duration > Duration.zero
      ? processedFrames *
            Duration.microsecondsPerSecond /
            duration.inMicroseconds
      : null;

  /// Mean camera frames delivered per second, or `null` if too short.
  double? get cameraFps => duration > Duration.zero
      ? deliveredFrames *
            Duration.microsecondsPerSecond /
            duration.inMicroseconds
      : null;

  /// Lowest whole-second processed frame count, or `null` if no whole
  /// second was measured.
  int? get minWindowFps =>
      windowFps.isEmpty ? null : windowFps.reduce(math.min);

  /// 10th-percentile whole-second processed frame count (nearest rank).
  int? get p10WindowFps => _percentile([...windowFps]..sort(), 0.1);

  /// Fraction of processed frames in which [joint] had likelihood of at
  /// least [level]. Frames with no pose count as below. [level] is rounded
  /// down to a bin edge (multiples of `1 / histogramBins`).
  ///
  /// Returns `null` if no frames were processed or [joint] is not tracked.
  double? fractionAtLeast(Joint joint, double level) {
    final bins = jointHistograms[joint];
    return bins == null ? null : _fractionAtLeast(bins, level);
  }

  /// Fraction of processed frames in which *every* tracked joint had
  /// likelihood of at least [level] at once, or `null` if none processed.
  double? allTrackedFractionAtLeast(double level) =>
      _fractionAtLeast(allTrackedHistogram, level);

  double? _fractionAtLeast(List<int> bins, double level) {
    if (processedFrames == 0) return null;
    final first = (level.clamp(0.0, 1.0) * PoseStreamStats.histogramBins)
        .floor()
        .clamp(0, PoseStreamStats.histogramBins);
    var count = 0;
    for (var i = first; i < bins.length; i++) {
      count += bins[i];
    }
    return count / processedFrames;
  }

  /// A plain-text report for logging. Contains aggregates only.
  String toReport({List<double> levels = const [0.5, 0.7, 0.8, 0.9]}) {
    String ms(Duration? d) =>
        d == null ? '-' : (d.inMicroseconds / 1000).toStringAsFixed(1);
    String f(double? v, [int digits = 1]) =>
        v == null ? '-' : v.toStringAsFixed(digits);
    String pct(double? v) => v == null ? '-' : '${(v * 100).round()}%';

    final b = StringBuffer()
      ..writeln('duration_s: ${f(duration.inMilliseconds / 1000)}')
      ..writeln(
        'frames: delivered=$deliveredFrames dropped=$droppedFrames '
        'processed=$processedFrames with_pose=$framesWithPose',
      )
      ..writeln(
        'fps: camera=${f(cameraFps)} processed_mean=${f(meanFps)} '
        'processed_min_1s=${minWindowFps ?? '-'} '
        'processed_p10_1s=${p10WindowFps ?? '-'}',
      )
      ..writeln(
        'latency_ms: p50=${ms(latencyP50)} p95=${ms(latencyP95)} '
        'max=${ms(latencyMax)}',
      )
      ..writeln(
        'likelihood >= ${levels.join(' / ')} (share of processed frames):',
      );
    for (final joint in jointHistograms.keys) {
      b.writeln(
        '  ${joint.name}: '
        '${levels.map((l) => pct(fractionAtLeast(joint, l))).join(' / ')}',
      );
    }
    b.writeln(
      '  ALL tracked: '
      '${levels.map((l) => pct(allTrackedFractionAtLeast(l))).join(' / ')}',
    );
    return b.toString();
  }
}
