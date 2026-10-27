import 'dart:io';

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

PoseFixture load(String name) =>
    PoseFixture.decode(File('test/fixtures/recorded/$name').readAsStringSync());

void main() {
  group('nearSideFromFacing', () {
    final shoulders = {
      Joint.leftShoulder: p(205, 200),
      Joint.rightShoulder: p(195, 200),
    };

    test('nose towards +x means the right side is near', () {
      final f = frame({...shoulders, Joint.nose: p(240, 150)});
      expect(nearSideFromFacing(f), Side.right);
      expect(isPlausibleSideView(f, nearSide: Side.right), isTrue);
      expect(isPlausibleSideView(f, nearSide: Side.left), isFalse);
    });

    test('nose towards -x means the left side is near', () {
      final f = frame({...shoulders, Joint.nose: p(160, 150)});
      expect(nearSideFromFacing(f), Side.left);
      expect(isPlausibleSideView(f, nearSide: Side.left), isTrue);
    });

    test('not measurable is implausible', () {
      expect(nearSideFromFacing(frame({...shoulders})), isNull);
      final low = frame({...shoulders, Joint.nose: p(240, 150, 0.1)});
      expect(isPlausibleSideView(low, nearSide: Side.right), isFalse);
      final level = frame({...shoulders, Joint.nose: p(200, 150)});
      expect(nearSideFromFacing(level), isNull);
      expect(isPlausibleSideView(frame({}), nearSide: Side.left), isFalse);
    });
  });

  // Both split squat takes were scripted "left side to the camera", but the
  // facing direction says the right side was nearest in almost every
  // front-camera frame. ML Kit's depth (z) agrees: right shoulder and hip
  // are closer. The developer most likely stood the other way round, so the
  // rep tests use nearSide: right for these takes (see the PR notes).
  group('split squat fixtures', () {
    double share(PoseFixture f, Side near) {
      final pose = f.frames.where((x) => x.landmarks.isNotEmpty).toList();
      return pose.where((x) => isPlausibleSideView(x, nearSide: near)).length /
          pose.length;
    }

    test('front camera: facing is consistent with the right side near', () {
      final f = load(
        'split_squat_side_v1_front_developer_20261026T094146Z.json',
      );
      expect(share(f, Side.right), greaterThan(0.99));
      expect(share(f, Side.left), lessThan(0.01));
    });

    test('rear camera: about a third of pose frames are implausible', () {
      final f = load(
        'split_squat_side_v1_rear_developer_20261026T095034Z.json',
      );
      final s = share(f, Side.right);
      expect(s, greaterThan(0.5));
      expect(s, lessThan(0.8));
    });
  });
}
