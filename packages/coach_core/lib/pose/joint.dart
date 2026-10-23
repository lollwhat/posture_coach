/// A body landmark tracked by the pose detector.
///
/// Mirrors the 33 ML Kit pose landmarks, but is defined here so ML Kit types
/// never cross into `coach_core`.
///
/// `left`/`right` always mean the user's **anatomical** side: [leftShoulder]
/// is the user's own left shoulder, wherever it appears in the image. Any
/// front-camera mirroring or detector side-swapping is corrected once, in the
/// platform adapter, never here.
///
/// The enum [name] is the stable JSON key used in recorded fixtures, so do not
/// rename values without migrating fixtures.
enum Joint {
  nose,
  leftEyeInner,
  leftEye,
  leftEyeOuter,
  rightEyeInner,
  rightEye,
  rightEyeOuter,
  leftEar,
  rightEar,
  leftMouth,
  rightMouth,
  leftShoulder,
  rightShoulder,
  leftElbow,
  rightElbow,
  leftWrist,
  rightWrist,
  leftPinky,
  rightPinky,
  leftIndex,
  rightIndex,
  leftThumb,
  rightThumb,
  leftHip,
  rightHip,
  leftKnee,
  rightKnee,
  leftAnkle,
  rightAnkle,
  leftHeel,
  rightHeel,
  leftFootIndex,
  rightFootIndex,
}
