/// Which way the camera faces. Our own type so camera plugin types stay in
/// `lib/platform/`.
enum CameraFacing { front, back }

/// How a raw camera buffer relates to the upright image that landmarks are
/// expressed in.
///
/// The app UI and capture orientation are locked to portrait-up, so the
/// device orientation term is always 0 here.
final class FrameGeometry {
  const FrameGeometry({
    required this.rotationDegrees,
    required this.uprightWidth,
    required this.uprightHeight,
    required this.bufferMirrored,
  });

  /// Rotation to pass to the detector so it sees the image upright.
  final int rotationDegrees;

  /// Size of the upright image the detector's coordinates are in.
  final int uprightWidth;
  final int uprightHeight;

  /// Whether the buffer the detector sees is horizontally mirrored, so that
  /// detector coordinates and left/right labels must be un-mirrored.
  final bool bufferMirrored;

  /// Geometry for a buffer of [bufferWidth] x [bufferHeight].
  ///
  /// - iOS: the camera plugin rotates buffers via the capture connection
  ///   (locked to portrait), and mirrors front-camera buffers
  ///   (`AVCaptureConnection.isVideoMirrored`). ML Kit's iOS bytes path
  ///   ignores the rotation field, so rotation must already be 0.
  /// - Android: CameraX buffers are in sensor orientation and not mirrored;
  ///   ML Kit applies [rotationDegrees] and returns upright coordinates.
  factory FrameGeometry.forBuffer({
    required bool isIOS,
    required CameraFacing facing,
    required int sensorOrientation,
    required int bufferWidth,
    required int bufferHeight,
  }) {
    if (isIOS) {
      return FrameGeometry(
        rotationDegrees: 0,
        uprightWidth: bufferWidth,
        uprightHeight: bufferHeight,
        bufferMirrored: facing == CameraFacing.front,
      );
    }
    // Device orientation is portrait-up (0) for both lenses, so the
    // front/back compensation formulas reduce to the sensor orientation.
    final rotation = sensorOrientation % 360;
    final swap = rotation == 90 || rotation == 270;
    return FrameGeometry(
      rotationDegrees: rotation,
      uprightWidth: swap ? bufferHeight : bufferWidth,
      uprightHeight: swap ? bufferWidth : bufferHeight,
      bufferMirrored: false,
    );
  }

  @override
  String toString() =>
      'FrameGeometry(rot: $rotationDegrees, '
      'upright: ${uprightWidth}x$uprightHeight, mirrored: $bufferMirrored)';
}
