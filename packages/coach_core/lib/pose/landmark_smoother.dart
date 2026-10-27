import 'dart:math' as math;

import 'joint.dart';
import 'landmark.dart';
import 'pose_frame.dart';

/// Exponential moving average of landmark positions over time (PP-3).
///
/// The smoothing factor comes from the time since the joint was last
/// updated, not from a fixed per-frame value:
/// `alpha = 1 - exp(-dt / timeConstant)`. A dropped frame or a slower camera
/// therefore smooths by the same amount per second, and after a long gap
/// `alpha` approaches 1, so a stale position never drags the new one.
///
/// Each joint is smoothed on its own. A landmark that is missing, has a
/// non-finite x or y, or is below [minLikelihood] is passed through as it
/// is and does not update the joint's state (the measurement layer treats it
/// as "not measurable"). [Landmark.likelihood] is always the current frame's
/// value, never averaged, so likelihood gating reacts at once. [Landmark.z]
/// is smoothed like x and y; a non-finite z passes through unsmoothed and
/// does not disturb the z state.
///
/// Feed frames in capture order. A timestamp at or before the joint's last
/// update restarts that joint from the new value.
final class LandmarkSmoother {
  LandmarkSmoother({
    this.timeConstant = defaultTimeConstant,
    this.minLikelihood = PoseFrame.defaultMinLikelihood,
  }) {
    if (timeConstant < Duration.zero) {
      throw ArgumentError.value(timeConstant, 'timeConstant', 'must be >= 0');
    }
  }

  /// Default EMA time constant.
  ///
  /// An engineering setting (lag against jitter), not a clinical threshold.
  /// Provisional: chosen on the Increment 1 baseline fixtures (26 Oct 2026,
  /// developer only), where it cuts the mean squared frame-to-frame change
  /// of knee and shoulder angles by 57 to 89 % at about 25 fps (alpha about
  /// 0.39) and adds roughly 80 ms of lag, well inside the NF-2 cue budget.
  static const Duration defaultTimeConstant = Duration(milliseconds: 80);

  /// Larger is smoother and slower. [Duration.zero] disables smoothing.
  final Duration timeConstant;

  /// Landmarks below this likelihood bypass the filter.
  final double minLikelihood;

  final Map<Joint, _JointState> _state = {};

  /// Returns [raw] with its usable landmarks smoothed.
  PoseFrame smooth(PoseFrame raw) {
    final out = <Joint, Landmark>{};
    for (final MapEntry(key: joint, value: l) in raw.landmarks.entries) {
      if (raw.landmark(joint, minLikelihood: minLikelihood) == null) {
        out[joint] = l;
        continue;
      }
      final s = _state[joint];
      final dt = s == null ? Duration.zero : raw.timestamp - s.at;
      final zOk = l.z.isFinite;
      if (s == null || dt <= Duration.zero) {
        _state[joint] = _JointState(raw.timestamp, l.x, l.y, zOk ? l.z : null);
        out[joint] = l;
        continue;
      }
      final a = alphaFor(dt);
      // A non-finite z passes through without touching the z state, so it
      // never sticks; z restarts from the next finite value.
      final z = !zOk
          ? s.z
          : s.z == null
          ? l.z
          : s.z! + a * (l.z - s.z!);
      final next = _JointState(
        raw.timestamp,
        s.x + a * (l.x - s.x),
        s.y + a * (l.y - s.y),
        z,
      );
      _state[joint] = next;
      out[joint] = Landmark(
        x: next.x,
        y: next.y,
        z: zOk ? z! : l.z,
        likelihood: l.likelihood,
      );
    }
    return PoseFrame(
      timestamp: raw.timestamp,
      imageWidth: raw.imageWidth,
      imageHeight: raw.imageHeight,
      landmarks: out,
    );
  }

  /// The weight given to a new value [dt] after the previous one.
  double alphaFor(Duration dt) {
    if (timeConstant == Duration.zero) return 1;
    return 1 - math.exp(-dt.inMicroseconds / timeConstant.inMicroseconds);
  }

  /// Forgets all state, e.g. when a new set starts.
  void reset() => _state.clear();
}

final class _JointState {
  const _JointState(this.at, this.x, this.y, this.z);
  final Duration at;
  final double x;
  final double y;

  /// `null` until a finite z has been seen.
  final double? z;
}
