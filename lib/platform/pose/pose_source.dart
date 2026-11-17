import 'package:flutter/widgets.dart';

import 'live_pose_source.dart';

/// A stream of pose detection results with a preview, as the coaching
/// features see it. [LivePoseSource] is the camera-backed implementation;
/// tests use a fake.
abstract interface class PoseSource {
  Stream<PipelineEvent> get events;

  /// The facing of the running camera, or `null` if stopped.
  CameraFacing? get facing;

  /// Starts (or restarts) the camera. Throws [CameraAccessDenied] if the
  /// person has not allowed camera access, or another exception if the
  /// camera is unavailable.
  Future<void> start(CameraFacing facing, CaptureResolution resolution);

  Future<void> stop();

  Future<void> dispose();

  /// The live preview with [overlay] stacked exactly on top of it.
  Widget buildPreview({Widget? overlay});
}

/// Camera access is denied or restricted for this app (ON-4). Our own type,
/// so plugin error codes stay in `lib/platform/`.
class CameraAccessDenied implements Exception {
  const CameraAccessDenied(this.detail);

  /// The platform's reason, for debugging.
  final String detail;

  @override
  String toString() => 'CameraAccessDenied: $detail';
}
