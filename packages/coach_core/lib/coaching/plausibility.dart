import '../pose/joint.dart';
import '../pose/pose_frame.dart';
import 'measurement.dart';

/// Side-view plausibility check (D12).
///
/// ML Kit's likelihood stays high when it swaps left and right in a side
/// view, so likelihood cannot catch it. A label swap also leaves every 2D
/// position where it was (only the names change), so no check on x and y
/// alone can see it. This check uses ML Kit's relative depth (z, smaller is
/// closer) instead: the near-side shoulder and hip should be closer to the
/// camera than the far-side ones. A swapped frame, or a person standing the
/// other way round from the setup, fails it.
///
/// z is used only for this yes/no check, never in angles or distances,
/// which stay 2D.
///
/// Measured on the Increment 1 split squat fixtures (26 Oct 2026): the
/// front-camera take passes in every pose frame; the rear-camera take fails
/// in 28 of its 386 pose frames (21 on depth order, 7 with a shoulder or hip
/// below the likelihood gate). An earlier facing-direction check (nose against the
/// shoulder midpoint) failed in 143 of 386 there, mostly good frames,
/// because the nose leads the shoulders by only about 9 px when upright,
/// and it could not detect swaps at all.
///
/// Returns the near side that depth implies, or `null` if a shoulder or hip
/// is not measurable, has a non-finite z, or the two sides are at equal
/// depth. Frames without z (which [Landmark] reads as 0) are therefore always
/// implausible in a side view; real ML Kit frames carry z.
Side? nearSideFromDepth(
  PoseFrame frame, {
  double minLikelihood = PoseFrame.defaultMinLikelihood,
}) {
  double? depth(Joint shoulder, Joint hip) {
    final s = frame.landmark(shoulder, minLikelihood: minLikelihood);
    final h = frame.landmark(hip, minLikelihood: minLikelihood);
    if (s == null || h == null) return null;
    final z = s.z + h.z;
    return z.isFinite ? z : null;
  }

  final left = depth(Joint.leftShoulder, Joint.leftHip);
  final right = depth(Joint.rightShoulder, Joint.rightHip);
  if (left == null || right == null || left == right) return null;
  return left < right ? Side.left : Side.right;
}

/// Whether [frame] looks like a side view with [nearSide] nearest the
/// camera. `false` when it cannot tell, so callers treat the frame as not
/// measurable.
bool isPlausibleSideView(
  PoseFrame frame, {
  required Side nearSide,
  double minLikelihood = PoseFrame.defaultMinLikelihood,
}) => nearSideFromDepth(frame, minLikelihood: minLikelihood) == nearSide;
