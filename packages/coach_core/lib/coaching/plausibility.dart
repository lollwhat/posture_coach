import '../pose/joint.dart';
import '../pose/pose_frame.dart';
import 'measurement.dart';

/// Side-view plausibility check (D12).
///
/// ML Kit's likelihood stays high when it swaps left and right in a side
/// view, so likelihood cannot catch it. This check uses the facing
/// direction instead: the nose sits in front of the shoulders.
///
/// Frames are in non-mirrored camera coordinates (the adapter un-mirrors
/// the front camera). Seen from the camera, a person with their **right**
/// side nearest faces image right (+x); with their **left** side nearest
/// they face image left (-x). A frame whose facing direction disagrees with
/// the near side fixed at setup is implausible and treated as not
/// measurable.
///
/// Returns the near side the frame's facing direction implies, or `null` if
/// the nose or either shoulder is not measurable, or the nose is exactly
/// level with the shoulder midpoint.
Side? nearSideFromFacing(
  PoseFrame frame, {
  double minLikelihood = PoseFrame.defaultMinLikelihood,
}) {
  final nose = frame.landmark(Joint.nose, minLikelihood: minLikelihood);
  final l = frame.landmark(Joint.leftShoulder, minLikelihood: minLikelihood);
  final r = frame.landmark(Joint.rightShoulder, minLikelihood: minLikelihood);
  if (nose == null || l == null || r == null) return null;
  final ahead = nose.x - (l.x + r.x) / 2;
  if (ahead == 0) return null;
  return ahead > 0 ? Side.right : Side.left;
}

/// Whether [frame] looks like a side view with [nearSide] nearest the
/// camera. `false` when it cannot tell, so callers treat the frame as not
/// measurable.
bool isPlausibleSideView(
  PoseFrame frame, {
  required Side nearSide,
  double minLikelihood = PoseFrame.defaultMinLikelihood,
}) => nearSideFromFacing(frame, minLikelihood: minLikelihood) == nearSide;
