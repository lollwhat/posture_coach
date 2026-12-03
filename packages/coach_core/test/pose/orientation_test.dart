import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

Landmark p(double x, double y, [double likelihood = 1]) =>
    Landmark(x: x, y: y, likelihood: likelihood);

PoseFrame frame(Map<Joint, Landmark> landmarks) => PoseFrame(
  timestamp: Duration.zero,
  imageWidth: 480,
  imageHeight: 640,
  landmarks: landmarks,
);

Map<Joint, Landmark> upright() => {
  Joint.nose: p(280, 150),
  Joint.leftEar: p(240, 160),
  Joint.leftHip: p(200, 400),
  Joint.rightHip: p(190, 400),
};

/// The same pose rotated 180 degrees in a 480 x 640 image.
Map<Joint, Landmark> upsideDown() => {
  for (final MapEntry(:key, :value) in upright().entries)
    key: p(480 - value.x, 640 - value.y),
};

void main() {
  group('headBelowHips', () {
    test('is false for an upright pose', () {
      expect(headBelowHips(frame(upright())), isFalse);
    });

    test('is true for the pose rotated 180 degrees', () {
      expect(headBelowHips(frame(upsideDown())), isTrue);
    });

    test('is null with no measurable head point or hip', () {
      expect(headBelowHips(frame({Joint.leftHip: p(200, 400)})), isNull);
      expect(headBelowHips(frame({Joint.nose: p(200, 100)})), isNull);
      expect(
        headBelowHips(
          frame({
            ...upright(),
            Joint.leftHip: p(0, 0, 0.1),
            Joint.rightHip: p(0, 0, 0.1),
          }),
        ),
        isNull,
        reason: 'low-likelihood hips are not measurable',
      );
    });
  });

  group('OrientationTally', () {
    test('upside down only when most readable frames are inverted', () {
      final t = OrientationTally()
        ..add(frame(upsideDown()))
        ..add(frame(upsideDown()))
        ..add(frame(upright()))
        ..add(null)
        ..add(frame({}));
      expect(t.upsideDown, isTrue);
      t.add(frame(upright()));
      expect(t.upsideDown, isFalse, reason: 'a tie is not upside down');
    });

    test('an empty tally is not upside down', () {
      expect(OrientationTally().upsideDown, isFalse);
    });
  });
}
