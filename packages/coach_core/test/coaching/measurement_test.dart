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

Measurement m(Map<String, Object?> json) => Measurement.fromJson(json);

final front = MeasureContext(view: CameraView.front);
final sideRightNear = MeasureContext(
  view: CameraView.side,
  nearSide: Side.right,
);

/// Front view, shoulders 100 px apart. Left elbow 20 px above the left
/// shoulder, right elbow 10 px below the right shoulder. Image x of the
/// user's left is larger (non-mirrored camera image, facing the camera).
final frontPose = frame({
  Joint.leftShoulder: p(300, 200),
  Joint.rightShoulder: p(200, 200),
  Joint.leftElbow: p(350, 180),
  Joint.rightElbow: p(150, 210),
  Joint.leftWrist: p(350, 120),
  Joint.rightWrist: p(150, 150),
  Joint.leftHip: p(290, 400),
  Joint.rightHip: p(210, 400),
});

/// Side view, right side near: right shoulder 200 px above the right hip
/// (torso length 200). Right knee at 90 degrees; left knee straight.
final sidePose = frame({
  Joint.rightShoulder: p(240, 100),
  Joint.rightHip: p(240, 300),
  Joint.rightKnee: p(340, 300),
  Joint.rightAnkle: p(340, 450),
  Joint.leftShoulder: p(250, 105),
  Joint.leftHip: p(250, 305),
  Joint.leftKnee: p(250, 420),
  Joint.leftAnkle: p(250, 540),
});

void main() {
  group('BodyPoint', () {
    test('maps to the anatomical joint on each side', () {
      expect(BodyPoint.knee.joint(Side.left), Joint.leftKnee);
      expect(BodyPoint.footIndex.joint(Side.right), Joint.rightFootIndex);
      expect(BodyPoint.eyeInner.joint(Side.left), Joint.leftEyeInner);
      expect(BodyPoint.nose.joint(Side.right), Joint.nose);
    });

    test('every sided point has both joints', () {
      for (final b in BodyPoint.values) {
        for (final s in Side.values) {
          expect(() => b.joint(s), returnsNormally, reason: b.name);
        }
      }
    });
  });

  group('MeasureContext', () {
    test('side view needs a near side', () {
      expect(() => MeasureContext(view: CameraView.side), throwsArgumentError);
    });

    test('near and far resolve through the near side', () {
      expect(sideRightNear.resolve(SideSelector.near), Side.right);
      expect(sideRightNear.resolve(SideSelector.far), Side.left);
      expect(() => front.resolve(SideSelector.near), throwsStateError);
    });

    test('body size: shoulder width in front, near torso length in side', () {
      expect(front.bodySize(frontPose), 100);
      expect(sideRightNear.bodySize(sidePose), 200);
    });

    test('body size is null when zero or missing', () {
      final same = frame({
        Joint.leftShoulder: p(10, 10),
        Joint.rightShoulder: p(10, 10),
      });
      expect(front.bodySize(same), isNull);
      expect(front.bodySize(frame({Joint.leftShoulder: p(1, 1)})), isNull);
    });
  });

  group('measurement types', () {
    test('jointAngle on the near side', () {
      final knee = m({
        'type': 'jointAngle',
        'points': ['hip', 'knee', 'ankle'],
        'side': 'near',
      });
      expect(knee.measure(sidePose, sideRightNear), closeTo(90, 1e-9));
      final far = m({
        'type': 'jointAngle',
        'points': ['hip', 'knee', 'ankle'],
        'side': 'far',
      });
      expect(far.measure(sidePose, sideRightNear), closeTo(180, 1e-9));
    });

    test('segmentTilt: trunk 45 degrees from vertical', () {
      final pose = frame({
        Joint.rightHip: p(100, 300),
        Joint.rightShoulder: p(200, 200),
      });
      final tilt = m({
        'type': 'segmentTilt',
        'points': ['hip', 'shoulder'],
        'side': 'right',
      });
      expect(tilt.measure(pose, front), closeTo(45, 1e-9));
    });

    test('verticalOffset is divided by the body-size reference', () {
      final elbow = m({
        'type': 'verticalOffset',
        'points': ['shoulder', 'elbow'],
        'side': 'left',
      });
      // 20 px above, shoulder width 100.
      expect(elbow.measure(frontPose, front), closeTo(0.2, 1e-12));
      final wristMean = m({
        'type': 'verticalOffset',
        'points': ['shoulder', 'wrist'],
        'side': 'mean',
      });
      // Left wrist 80 px above, right 50 px above: mean 65 / 100.
      expect(wristMean.measure(frontPose, front), closeTo(0.65, 1e-12));
    });

    test('verticalOffset in a side view uses torso length', () {
      final hipAboveKnee = m({
        'type': 'verticalOffset',
        'points': ['knee', 'hip'],
        'side': 'near',
      });
      // Right hip level with the right knee.
      expect(hipAboveKnee.measure(sidePose, sideRightNear), 0);
      final ankle = m({
        'type': 'verticalOffset',
        'points': ['ankle', 'hip'],
        'side': 'near',
      });
      expect(ankle.measure(sidePose, sideRightNear), closeTo(150 / 200, 1e-12));
    });

    test('verticalOffset is scale-free', () {
      Measurement elbow() => m({
        'type': 'verticalOffset',
        'points': ['shoulder', 'elbow'],
        'side': 'left',
      });
      final doubled = frame({
        for (final MapEntry(:key, :value) in frontPose.landmarks.entries)
          key: p(value.x * 2, value.y * 2),
      });
      expect(
        elbow().measure(doubled, front),
        closeTo(elbow().measure(frontPose, front)!, 1e-12),
      );
    });

    test('leftRightDifference, signed and absolute', () {
      Map<String, Object?> json(bool abs) => {
        'type': 'leftRightDifference',
        'absolute': abs,
        'of': {
          'type': 'verticalOffset',
          'points': ['shoulder', 'elbow'],
        },
      };
      // Left +0.2, right -0.1.
      expect(m(json(false)).measure(frontPose, front), closeTo(0.3, 1e-12));
      final mirrored = frame({
        ...frontPose.landmarks,
        Joint.leftElbow: p(350, 210),
        Joint.rightElbow: p(150, 180),
      });
      expect(m(json(false)).measure(mirrored, front), closeTo(-0.3, 1e-12));
      expect(m(json(true)).measure(mirrored, front), closeTo(0.3, 1e-12));
    });

    test('mean is not measurable unless both sides are', () {
      final pose = frame({...frontPose.landmarks}..remove(Joint.rightWrist));
      final wristMean = m({
        'type': 'verticalOffset',
        'points': ['shoulder', 'wrist'],
        'side': 'mean',
      });
      expect(wristMean.measure(pose, front), isNull);
    });

    test(
      'null for low likelihood, missing landmark or zero-length segment',
      () {
        final knee = m({
          'type': 'jointAngle',
          'points': ['hip', 'knee', 'ankle'],
          'side': 'right',
        });
        final low = frame({
          ...sidePose.landmarks,
          Joint.rightKnee: p(340, 300, 0.2),
        });
        expect(knee.measure(low, sideRightNear), isNull);
        final missing = frame(
          {...sidePose.landmarks}..remove(Joint.rightAnkle),
        );
        expect(knee.measure(missing, sideRightNear), isNull);
        final collapsed = frame({
          ...sidePose.landmarks,
          Joint.rightAnkle: p(340, 300),
        });
        expect(knee.measure(collapsed, sideRightNear), isNull);
        expect(knee.measure(frame({}), sideRightNear), isNull);
      },
    );

    test('joints lists what is read, for highlighting', () {
      final knee = m({
        'type': 'jointAngle',
        'points': ['hip', 'knee', 'ankle'],
        'side': 'near',
      });
      expect(knee.joints(sideRightNear), {
        Joint.rightHip,
        Joint.rightKnee,
        Joint.rightAnkle,
      });
      expect(knee.usesNearOrFar, isTrue);
    });
  });

  group('Measurement.fromJson rejects', () {
    void bad(Map<String, Object?> json) =>
        expect(() => m(json), throwsFormatException, reason: '$json');

    test('malformed input', () {
      bad({
        'type': 'nope',
        'points': ['knee'],
        'side': 'left',
      });
      bad({
        'points': ['hip', 'knee', 'ankle'],
        'side': 'left',
      });
      bad({
        'type': 'jointAngle',
        'points': ['hip', 'knee'],
        'side': 'left',
      });
      bad({
        'type': 'jointAngle',
        'points': ['hip', 'shin', 'ankle'],
        'side': 'left',
      });
      bad({
        'type': 'jointAngle',
        'points': ['hip', 'knee', 'ankle'],
        'side': 'up',
      });
      bad({
        'type': 'jointAngle',
        'points': ['hip', 'knee', 'ankle'],
      });
      bad({
        'type': 'leftRightDifference',
        'of': {
          'type': 'segmentTilt',
          'points': ['hip', 'shoulder'],
          'side': 'left',
        },
      });
      bad({
        'type': 'leftRightDifference',
        'of': {
          'type': 'leftRightDifference',
          'of': {
            'type': 'segmentTilt',
            'points': ['hip', 'shoulder'],
          },
        },
      });
    });
  });
}
