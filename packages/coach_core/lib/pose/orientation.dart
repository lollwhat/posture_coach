import '../pose/joint.dart';
import '../pose/pose_frame.dart';

// Phone orientation rule (D43): first written for the posture check (HE-5,
// D31, removed by D39/D43), now used by coaching framing (LiveCoach).
//
// An upside-down phone (camera at the bottom) gives inverted landmarks: the
// head appears below the hips (docs/progress.md known issues, 28 Nov). This
// is a geometric fact about the image, not a clinical threshold: in an
// upright image (y grows downwards) the head is always above the hips.

/// Whether the head is below the hips in [frame]: the mean y of the
/// measurable head points (nose, both ears) is greater than the mean y of
/// the measurable hips.
///
/// `null` when no head point or no hip is measurable, so callers treat the
/// frame as "cannot tell".
bool? headBelowHips(
  PoseFrame frame, {
  double minLikelihood = PoseFrame.defaultMinLikelihood,
}) {
  double? meanY(List<Joint> joints) {
    final ys = [
      for (final j in joints)
        ?frame.landmark(j, minLikelihood: minLikelihood)?.y,
    ];
    if (ys.isEmpty) return null;
    return ys.reduce((a, b) => a + b) / ys.length;
  }

  final head = meanY(const [Joint.nose, Joint.leftEar, Joint.rightEar]);
  final hips = meanY(const [Joint.leftHip, Joint.rightHip]);
  if (head == null || hips == null) return null;
  return head > hips;
}

/// Counts [headBelowHips] over a capture and decides whether the phone was
/// upside down: more frames with the head below the hips than above.
final class OrientationTally {
  int below = 0;
  int above = 0;

  void add(PoseFrame? frame) {
    if (frame == null) return;
    switch (headBelowHips(frame)) {
      case true:
        below++;
      case false:
        above++;
      case null:
    }
  }

  /// True when most readable frames had the head below the hips.
  bool get upsideDown => below > above;
}
