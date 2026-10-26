import 'package:coach_core/coach_core.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'frame_geometry.dart';

/// Converts an ML Kit [Pose] into a [PoseFrame].
///
/// This is the one place mirroring is handled. If the detector saw a
/// mirrored buffer ([FrameGeometry.bufferMirrored]), it labelled sides as
/// if the mirror image were a real person, so its "left" is the user's
/// anatomical right. We flip x back (`x' = width - x`) and swap left/right
/// labels, which yields what the detector would report on the un-mirrored
/// image. Output is therefore always "as a non-mirrored camera sees the
/// user", with anatomical side labels, for both cameras.
PoseFrame poseFrameFromMlKit(
  Pose pose, {
  required Duration timestamp,
  required FrameGeometry geometry,
}) {
  final width = geometry.uprightWidth;
  final mirrored = geometry.bufferMirrored;
  return PoseFrame(
    timestamp: timestamp,
    imageWidth: width,
    imageHeight: geometry.uprightHeight,
    landmarks: {
      for (final MapEntry(:key, :value) in pose.landmarks.entries)
        if (_jointByType[key] case final joint?)
          (mirrored ? oppositeSide(joint) : joint): Landmark(
            x: mirrored ? width - value.x : value.x,
            y: value.y,
            z: value.z,
            likelihood: value.likelihood,
          ),
    },
  );
}

/// The same body point on the other side ([Joint.leftHip] ->
/// [Joint.rightHip]); midline joints such as [Joint.nose] map to themselves.
Joint oppositeSide(Joint joint) => _opposite[joint]!;

final Map<Joint, Joint> _opposite = () {
  final byName = Joint.values.asNameMap();
  String swap(String n) => n.startsWith('left')
      ? 'right${n.substring(4)}'
      : n.startsWith('right')
      ? 'left${n.substring(5)}'
      : n;
  return {for (final j in Joint.values) j: byName[swap(j.name)]!};
}();

// ML Kit and coach_core use the same landmark names; unknown future ML Kit
// types are skipped rather than crashing.
final Map<PoseLandmarkType, Joint> _jointByType = () {
  final byName = Joint.values.asNameMap();
  return {for (final t in PoseLandmarkType.values) t: ?byName[t.name]};
}();
