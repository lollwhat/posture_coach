import 'package:coach_core/coach_core.dart';

/// An exercise x camera view combination measured in the Increment 1 pose
/// spike.
///
/// Spike-only configuration. Real exercise definitions, including required
/// joints, will be versioned JSON assets (RE-3).
enum SpikeSetup {
  splitSquatSide('Split squat · side', _splitSquatJoints),
  wallSlideFront('Wall slide · front', _wallSlideJoints),
  wallSlideSide('Wall slide · side', _wallSlideJoints);

  const SpikeSetup(this.label, this.requiredJoints);

  final String label;

  /// Joints the exercise needs, both sides, in display order.
  final List<Joint> requiredJoints;
}

const _splitSquatJoints = [
  Joint.leftShoulder,
  Joint.rightShoulder,
  Joint.leftHip,
  Joint.rightHip,
  Joint.leftKnee,
  Joint.rightKnee,
  Joint.leftAnkle,
  Joint.rightAnkle,
];

const _wallSlideJoints = [
  Joint.leftShoulder,
  Joint.rightShoulder,
  Joint.leftElbow,
  Joint.rightElbow,
  Joint.leftWrist,
  Joint.rightWrist,
  Joint.leftHip,
  Joint.rightHip,
];
