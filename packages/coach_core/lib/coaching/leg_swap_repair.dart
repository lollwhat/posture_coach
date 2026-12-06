import '../pose/joint.dart';
import '../pose/landmark.dart';
import '../pose/pose_frame.dart';
import 'measurement.dart';

/// The leg joints a swap exchanges, left with right. Hips are included: a
/// repair of the lower legs only gave worse rep results on the recordings
/// (docs/evaluation/split-squat-leg-swaps.md, Hips).
const _legJoints = [
  (Joint.leftHip, Joint.rightHip),
  (Joint.leftKnee, Joint.rightKnee),
  (Joint.leftAnkle, Joint.rightAnkle),
  (Joint.leftHeel, Joint.rightHeel),
  (Joint.leftFootIndex, Joint.rightFootIndex),
];

/// Repairs an ML Kit left/right leg label swap in one raw side-view frame of
/// a split stance (M14; the "stance" rule in
/// docs/evaluation/split-squat-leg-swaps.md).
///
/// The way the person faces is where the toes point from the heels: the sum
/// over both feet of foot index x minus heel x, each foot only when both of
/// its landmarks pass [minLikelihood]. Summing both feet makes it the same
/// whichever way the legs are labelled. The leading foot (the anatomical side
/// that [leadingFoot] names, given [nearSide]) should be ahead of the other
/// one along that direction. If its ankle is behind, the frame's hip, knee,
/// ankle, heel and foot index are swapped left for right; everything else
/// (face, arms, shoulders) is left as it is.
///
/// Decides from this frame alone, so it cannot carry an error from one frame
/// to the next. Returns [frame] itself when the facing sum is 0, either
/// ankle is not measurable, the ankles are at the same x, or the leading
/// ankle is already ahead. A repaired frame has its leading ankle ahead and
/// the same facing sum, so repairing it again returns it unchanged.
///
/// Decides from signs alone: there is no minimum foot length or ankle gap,
/// so with the feet close together (for example while stepping into
/// position) a few pixels of jitter can flip it.
PoseFrame repairLegSwap(
  PoseFrame frame, {
  required Side nearSide,
  required SideSelector leadingFoot,
  double minLikelihood = PoseFrame.defaultMinLikelihood,
}) {
  final lead = switch (leadingFoot) {
    SideSelector.near => nearSide,
    SideSelector.far => nearSide.other,
    _ => throw ArgumentError.value(
      leadingFoot,
      'leadingFoot',
      'must be near or far',
    ),
  };
  Landmark? p(Joint j) => frame.landmark(j, minLikelihood: minLikelihood);

  // TODO(threshold): source needed. A minimum foot length (toe to heel) for
  // a foot to count towards the facing direction; none yet, so any non-zero
  // sum decides (M14, developer's data needed first).
  var facing = 0.0;
  for (final (toe, heel) in const [
    (Joint.leftFootIndex, Joint.leftHeel),
    (Joint.rightFootIndex, Joint.rightHeel),
  ]) {
    final t = p(toe), h = p(heel);
    if (t != null && h != null) facing += t.x - h.x;
  }
  final (leadAnkle, otherAnkle) = lead == Side.left
      ? (p(Joint.leftAnkle), p(Joint.rightAnkle))
      : (p(Joint.rightAnkle), p(Joint.leftAnkle));
  if (facing == 0 || leadAnkle == null || otherAnkle == null) return frame;
  // TODO(threshold): source needed. A minimum ankle gap below which the
  // order is not trusted (feet close together); none yet (M14).
  final ahead = (leadAnkle.x - otherAnkle.x) * facing.sign;
  if (!(ahead < 0)) return frame;
  return swapLegs(frame);
}

/// [frame] with hip, knee, ankle, heel and foot index swapped left for
/// right. Other landmarks are kept as they are.
PoseFrame swapLegs(PoseFrame frame) {
  final m = Map.of(frame.landmarks);
  for (final (l, r) in _legJoints) {
    final a = frame.landmarks[l], b = frame.landmarks[r];
    m.remove(l);
    m.remove(r);
    if (b != null) m[l] = b;
    if (a != null) m[r] = a;
  }
  return PoseFrame(
    timestamp: frame.timestamp,
    imageWidth: frame.imageWidth,
    imageHeight: frame.imageHeight,
    landmarks: m,
  );
}
