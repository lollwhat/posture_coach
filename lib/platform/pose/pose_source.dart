import 'package:flutter/widgets.dart';

import 'live_pose_source.dart';

/// A stream of pose detection results with a preview, as the coaching
/// features see it. [LivePoseSource] is the camera-backed implementation;
/// tests use a fake.
abstract interface class PoseSource {
  Stream<PipelineEvent> get events;

  /// The facing of the running camera, or `null` if stopped.
  CameraFacing? get facing;

  /// Starts (or restarts) the camera. Throws if it is unavailable or
  /// permission is denied.
  Future<void> start(CameraFacing facing, CaptureResolution resolution);

  Future<void> stop();

  Future<void> dispose();

  /// The live preview with [overlay] stacked exactly on top of it.
  Widget buildPreview({Widget? overlay});
}
