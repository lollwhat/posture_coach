import 'dart:math' as math;

import 'statistics.dart';

/// A still period in a measurement series: the person held a pose (O1).
final class Hold {
  const Hold({
    required this.start,
    required this.end,
    required this.frames,
    required this.median,
    required this.min,
    required this.max,
  });

  final Duration start;
  final Duration end;
  final int frames;

  /// The app's value for the hold: the median over its frames.
  final double median;
  final double min;
  final double max;

  Duration get duration => end - start;
}

/// Finds holds in [series], a measurement over time in capture order
/// (`null` = not measurable that frame).
///
/// A hold is a run of measurable frames whose values stay within
/// [maxRange] of each other for at least [minDuration]. Runs are grown
/// greedily from the earliest frame; an unmeasurable frame ends a run.
/// These are tool settings for finding still periods, not form thresholds:
/// print the holds and check them against the photos before comparing.
List<Hold> detectHolds(
  List<(Duration, double?)> series, {
  double maxRange = 4,
  Duration minDuration = const Duration(seconds: 2),
}) {
  final holds = <Hold>[];
  var i = 0;
  while (i < series.length) {
    if (series[i].$2 == null) {
      i++;
      continue;
    }
    var lo = series[i].$2!, hi = lo;
    var j = i;
    while (j + 1 < series.length) {
      final v = series[j + 1].$2;
      if (v == null) break;
      final nlo = math.min(lo, v), nhi = math.max(hi, v);
      if (nhi - nlo > maxRange) break;
      lo = nlo;
      hi = nhi;
      j++;
    }
    if (series[j].$1 - series[i].$1 >= minDuration) {
      final values = [for (var k = i; k <= j; k++) series[k].$2!];
      holds.add(
        Hold(
          start: series[i].$1,
          end: series[j].$1,
          frames: values.length,
          median: median(values)!,
          min: lo,
          max: hi,
        ),
      );
      i = j + 1;
    } else {
      i++;
    }
  }
  return holds;
}

/// Agreement between app angles and hand-measured reference angles on the
/// same poses (O1): mean absolute error against the ≤ 10° target (spec
/// section 10, provisional), with bias and Bland–Altman 95% limits of
/// agreement (Bland and Altman, 1986).
final class AngleAgreement {
  AngleAgreement(List<double> app, List<double> reference)
    : app = List.unmodifiable(app),
      reference = List.unmodifiable(reference) {
    if (app.length != reference.length) {
      throw ArgumentError(
        '${app.length} app angles but ${reference.length} reference angles',
      );
    }
    if (app.isEmpty) throw ArgumentError('No angles to compare');
  }

  final List<double> app;
  final List<double> reference;

  int get n => app.length;

  /// App minus reference, per pose.
  List<double> get differences => [
    for (var i = 0; i < n; i++) app[i] - reference[i],
  ];

  double get meanAbsoluteError =>
      differences.map((d) => d.abs()).reduce((a, b) => a + b) / n;

  double get maxAbsoluteError =>
      differences.map((d) => d.abs()).reduce(math.max);

  /// Mean of app minus reference: positive means the app reads higher.
  double get bias => differences.reduce((a, b) => a + b) / n;

  /// Sample SD of the differences; `null` with one pose.
  double? get sdOfDifferences {
    if (n < 2) return null;
    final b = bias;
    final ss = differences
        .map((d) => (d - b) * (d - b))
        .reduce((a, c) => a + c);
    return math.sqrt(ss / (n - 1));
  }

  /// Bias ± 1.96 SD; `null` with one pose.
  (double, double)? get limitsOfAgreement {
    final sd = sdOfDifferences;
    return sd == null ? null : (bias - z95 * sd, bias + z95 * sd);
  }
}
