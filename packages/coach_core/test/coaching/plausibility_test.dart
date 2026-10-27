import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'swap.dart';

Landmark p(double x, double y, {double z = 0, double likelihood = 1}) =>
    Landmark(x: x, y: y, z: z, likelihood: likelihood);

PoseFrame frame(Map<Joint, Landmark> landmarks) => PoseFrame(
  timestamp: Duration.zero,
  imageWidth: 480,
  imageHeight: 640,
  landmarks: landmarks,
);

PoseFixture load(String name) =>
    PoseFixture.decode(File('test/fixtures/recorded/$name').readAsStringSync());

void main() {
  group('nearSideFromDepth', () {
    // Right side 50 depth units closer than the left.
    PoseFrame side({double leftZ = 50, double rightZ = -50}) => frame({
      Joint.leftShoulder: p(205, 200, z: leftZ),
      Joint.rightShoulder: p(195, 200, z: rightZ),
      Joint.leftHip: p(205, 400, z: leftZ),
      Joint.rightHip: p(195, 400, z: rightZ),
    });

    /// The same frame with every left/right label swapped, as ML Kit does
    /// in a swap: positions and depths unchanged, names exchanged.
    PoseFrame swapped(PoseFrame f) => frame({
      for (final MapEntry(:key, :value) in f.landmarks.entries)
        mirrorJoint(key): value,
    });

    test('the side with the smaller z is near', () {
      expect(nearSideFromDepth(side()), Side.right);
      expect(nearSideFromDepth(side(leftZ: -10, rightZ: 30)), Side.left);
      expect(isPlausibleSideView(side(), nearSide: Side.right), isTrue);
      expect(isPlausibleSideView(side(), nearSide: Side.left), isFalse);
    });

    test('a left/right label swap is caught', () {
      expect(
        isPlausibleSideView(swapped(side()), nearSide: Side.right),
        isFalse,
      );
    });

    test('not measurable is implausible', () {
      final f = side();
      final missingHip = frame({...f.landmarks}..remove(Joint.leftHip));
      expect(nearSideFromDepth(missingHip), isNull);
      final low = frame({
        ...f.landmarks,
        Joint.leftHip: p(205, 400, z: 50, likelihood: 0.1),
      });
      expect(isPlausibleSideView(low, nearSide: Side.right), isFalse);
      final nanZ = frame({
        ...f.landmarks,
        Joint.leftHip: p(205, 400, z: double.nan),
      });
      expect(nearSideFromDepth(nanZ), isNull);
      expect(nearSideFromDepth(side(leftZ: 0, rightZ: 0)), isNull);
      expect(isPlausibleSideView(frame({}), nearSide: Side.left), isFalse);
    });
  });

  // Both split squat takes were scripted "left side to the camera", but
  // depth says the right side was nearest in every front-camera frame. The
  // facing direction agrees (nose ahead of the shoulders towards +x, which
  // in non-mirrored camera coordinates means right side near), and the
  // left ankle is ahead: right side to the camera, left foot forward. So
  // the rep tests use nearSide: right for these takes, and the near knee
  // they follow is the back leg (see the PR notes).
  group('split squat fixtures', () {
    double share(PoseFixture f, Side near) {
      final pose = f.frames.where((x) => x.landmarks.isNotEmpty).toList();
      return pose.where((x) => isPlausibleSideView(x, nearSide: near)).length /
          pose.length;
    }

    test('front camera: depth says the right side is near', () {
      final f = load(
        'split_squat_side_v1_front_developer_20261026T094146Z.json',
      );
      expect(share(f, Side.right), greaterThan(0.99));
      expect(share(f, Side.left), lessThan(0.01));
    });

    test('rear camera: about 7 % of pose frames are implausible', () {
      final f = load(
        'split_squat_side_v1_rear_developer_20261026T095034Z.json',
      );
      final s = share(f, Side.right);
      expect(s, greaterThan(0.9));
      expect(s, lessThan(0.99));
    });
  });
}
