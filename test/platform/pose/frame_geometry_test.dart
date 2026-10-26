import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/platform/pose/frame_geometry.dart';

void main() {
  group('FrameGeometry.forBuffer', () {
    test('iOS: buffer already upright, front camera mirrored', () {
      final g = FrameGeometry.forBuffer(
        isIOS: true,
        facing: CameraFacing.front,
        sensorOrientation: 90,
        bufferWidth: 480,
        bufferHeight: 640,
      );
      expect(g.rotationDegrees, 0);
      expect((g.uprightWidth, g.uprightHeight), (480, 640));
      expect(g.bufferMirrored, isTrue);
    });

    test('iOS: back camera not mirrored', () {
      final g = FrameGeometry.forBuffer(
        isIOS: true,
        facing: CameraFacing.back,
        sensorOrientation: 90,
        bufferWidth: 480,
        bufferHeight: 640,
      );
      expect(g.bufferMirrored, isFalse);
    });

    test('Android: rotation from sensor, 90/270 swaps upright size', () {
      for (final facing in CameraFacing.values) {
        for (final (sensor, w, h) in [
          (90, 480, 640),
          (270, 480, 640),
          (0, 640, 480),
          (180, 640, 480),
        ]) {
          final g = FrameGeometry.forBuffer(
            isIOS: false,
            facing: facing,
            sensorOrientation: sensor,
            bufferWidth: 640,
            bufferHeight: 480,
          );
          expect(g.rotationDegrees, sensor);
          expect((g.uprightWidth, g.uprightHeight), (w, h));
          expect(g.bufferMirrored, isFalse);
        }
      }
    });
  });
}
