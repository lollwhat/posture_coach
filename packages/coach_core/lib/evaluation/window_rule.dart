import 'dart:math' as math;

import '../coaching/measurement.dart';
import '../pose/pose_frame.dart';
import 'domain_gap.dart';

// A frame rule read inside fixed time windows (sprint module D7, D50): the
// wall slide's `uneven_elbow_height` on REHAB24-6 Arm VW reps, whose time
// windows come from the dataset's labels rather than from the app's rep
// counting. How it is measured is pre-registered in
// `docs/evaluation/rehab24-6-plan.md` (section 8, module D7 amendment).
// Offline evaluation only, never used by the app.

/// For each window in [windows], the highest value [measurement] stayed
/// above, on consecutive measurable frames inside the window, for at least
/// [minDuration]; `null` when no such run lasts [minDuration].
///
/// A frame rule with `greaterThan` and that minimum duration fires in a
/// window exactly when this value is above its threshold ([firesAbove]).
/// A frame that is not measurable breaks the run, as in the app. Windows
/// include both ends; frames outside every window are ignored, and rep
/// phases are not used.
List<double?> sustainedPeaks({
  required List<PoseFrame> frames,
  required Measurement measurement,
  required MeasureContext context,
  required List<RepWindow> windows,
  required Duration minDuration,
}) {
  if (minDuration.isNegative) {
    throw ArgumentError.value(minDuration, 'minDuration', 'is negative');
  }
  return [
    for (final w in windows)
      () {
        if (w.end < w.start) throw ArgumentError('Window ends before start');
        final times = <Duration>[];
        final values = <double>[];
        double? best;
        for (final f in frames) {
          if (f.timestamp < w.start || f.timestamp > w.end) continue;
          final v = measurement.measure(f, context);
          if (v == null) {
            times.clear();
            values.clear();
            continue;
          }
          times.add(f.timestamp);
          values.add(v);
          // The latest start i with now - t_i >= minDuration gives the
          // shortest qualifying run, so the highest bound.
          double? bound;
          for (var i = times.length - 1; i >= 0; i--) {
            bound = bound == null ? values[i] : math.min(bound, values[i]);
            if (f.timestamp - times[i] >= minDuration) {
              if (best == null || bound > best) best = bound;
              break;
            }
          }
        }
        return best;
      }(),
  ];
}

/// Whether a `greaterThan` frame rule at [threshold] fires, given a
/// window's [sustainedPeaks] value.
bool firesAbove(double? sustainedPeak, double threshold) =>
    sustainedPeak != null && sustainedPeak > threshold;
