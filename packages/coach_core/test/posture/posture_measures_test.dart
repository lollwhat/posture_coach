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

final leftNear = MeasureContext(view: CameraView.side, nearSide: Side.left);
final rightNear = MeasureContext(view: CameraView.side, nearSide: Side.right);

/// Left side towards the camera, facing image-right. Torso: shoulder
/// (200, 200) to hip (200, 400), length 200. Ear 40 px forward of and 40 px
/// above the shoulder (45 degrees); nose 40 px ahead of the ear (0.2 torso
/// lengths).
Map<Joint, Landmark> profile({
  Landmark? ear,
  Landmark? nose,
  Landmark? shoulder,
  Landmark? hip,
}) => {
  Joint.nose: nose ?? p(280, 150),
  Joint.leftEar: ear ?? p(240, 160),
  Joint.leftShoulder: shoulder ?? p(200, 200),
  Joint.leftHip: hip ?? p(200, 400),
  // Far side: deliberately different, and must be ignored.
  Joint.rightEar: p(100, 100),
  Joint.rightShoulder: p(400, 300),
  Joint.rightHip: p(50, 500),
};

/// [landmarks] reflected about the vertical line x = 240: the same pose
/// facing the other way.
Map<Joint, Landmark> flipped(Map<Joint, Landmark> landmarks) => {
  for (final MapEntry(:key, :value) in landmarks.entries)
    key: Landmark(x: 480 - value.x, y: value.y, likelihood: value.likelihood),
};

/// [landmarks] scaled by [k] about the origin and moved by ([dx], [dy]).
Map<Joint, Landmark> moved(
  Map<Joint, Landmark> landmarks, {
  double k = 1,
  double dx = 0,
  double dy = 0,
}) => {
  for (final MapEntry(:key, :value) in landmarks.entries)
    key: Landmark(
      x: value.x * k + dx,
      y: value.y * k + dy,
      likelihood: value.likelihood,
    ),
};

void main() {
  issueTests();

  group('facingDirection', () {
    test('is 1 when the nose is to the right of the near ear', () {
      expect(facingDirection(frame(profile()), leftNear), 1);
    });

    test('is -1 when the pose faces the other way', () {
      expect(facingDirection(frame(flipped(profile())), leftNear), -1);
    });

    test('is null when the nose is too close to the ear horizontally', () {
      // 9 px < 0.05 x 200 px.
      final f = frame(profile(nose: p(249, 150)));
      expect(facingDirection(f, leftNear), isNull);
      // 11 px is enough.
      expect(facingDirection(frame(profile(nose: p(251, 150))), leftNear), 1);
    });

    test('is null when the nose, near ear or torso is not measurable', () {
      expect(
        facingDirection(frame(profile()..remove(Joint.nose)), leftNear),
        isNull,
      );
      expect(
        facingDirection(frame(profile(ear: p(240, 160, 0.2))), leftNear),
        isNull,
      );
      expect(
        facingDirection(frame(profile()..remove(Joint.leftHip)), leftNear),
        isNull,
      );
    });

    test('throws for a front view', () {
      expect(
        () => facingDirection(
          frame(profile()),
          MeasureContext(view: CameraView.front),
        ),
        throwsArgumentError,
      );
    });
  });

  group('headAngle', () {
    test('is 45 degrees with the ear as far forward as it is high', () {
      expect(headAngle(frame(profile()), leftNear), closeTo(45, 1e-9));
    });

    test('is 90 with the ear directly above the shoulder', () {
      final f = frame(profile(ear: p(200, 140), nose: p(250, 130)));
      expect(headAngle(f, leftNear), closeTo(90, 1e-9));
    });

    test('is above 90 with the ear behind the shoulder', () {
      // Ear 40 px behind and 40 px above the shoulder.
      final f = frame(profile(ear: p(160, 160), nose: p(200, 150)));
      expect(headAngle(f, leftNear), closeTo(135, 1e-9));
    });

    test('is negative with the ear below the shoulder', () {
      // Ear 40 px forward of and 40 px below the shoulder.
      final f = frame(profile(ear: p(240, 240), nose: p(280, 230)));
      expect(headAngle(f, leftNear), closeTo(-45, 1e-9));
    });

    test('is smaller the further forward the ear is', () {
      final upright = headAngle(frame(profile(ear: p(220, 120))), leftNear)!;
      final forward = headAngle(frame(profile(ear: p(260, 160))), leftNear)!;
      expect(forward, lessThan(upright));
    });

    test('reads the same facing either way', () {
      for (final ear in [p(240, 160), p(210, 120), p(170, 150)]) {
        final pose = profile(ear: ear, nose: p(ear.x + 40, ear.y - 10));
        expect(
          headAngle(frame(flipped(pose)), leftNear),
          closeTo(headAngle(frame(pose), leftNear)!, 1e-9),
        );
      }
    });

    test('does not change when the pose is moved or scaled', () {
      final base = headAngle(frame(profile()), leftNear)!;
      final f = frame(moved(profile(), k: 0.6, dx: 37, dy: -12));
      expect(headAngle(f, leftNear), closeTo(base, 1e-9));
    });

    test('reads the near side only', () {
      // Right side near: right ear 40 px forward and 40 px up from the right
      // shoulder, facing image-left (nose left of the right ear).
      final f = frame({
        Joint.nose: p(320, 150),
        Joint.rightEar: p(360, 160),
        Joint.rightShoulder: p(400, 200),
        Joint.rightHip: p(400, 400),
        Joint.leftEar: p(10, 10),
        Joint.leftShoulder: p(300, 600),
        Joint.leftHip: p(20, 20),
      });
      expect(headAngle(f, rightNear), closeTo(45, 1e-9));
    });

    test('is null when the ear or shoulder is missing, or they coincide', () {
      expect(
        headAngle(frame(profile()..remove(Joint.leftShoulder)), leftNear),
        isNull,
      );
      expect(
        headAngle(frame(profile(ear: p(240, 160, 0.1))), leftNear),
        isNull,
      );
      final same = frame(profile(ear: p(200, 200), nose: p(240, 190)));
      expect(headAngle(same, leftNear), isNull);
    });

    test('is null when the facing direction is unknown', () {
      expect(headAngle(frame(profile(nose: p(241, 150))), leftNear), isNull);
    });
  });

  group('shoulderAheadOfHip', () {
    test('is 0 with the shoulder directly above the hip', () {
      expect(shoulderAheadOfHip(frame(profile()), leftNear), 0);
    });

    test('is positive ahead and negative behind, in torso lengths', () {
      // Shoulder 30 px ahead, 160 px above: torso length 30-40-50 x 5.6.
      final ahead = frame(profile(shoulder: p(230, 240), ear: p(250, 190)));
      expect(shoulderAheadOfHip(ahead, leftNear), closeTo(30 / 162.788, 1e-4));
      final behind = frame(profile(shoulder: p(170, 240), ear: p(190, 190)));
      expect(
        shoulderAheadOfHip(behind, leftNear),
        closeTo(-30 / 162.788, 1e-4),
      );
    });

    test('reads the same facing either way, moved or scaled', () {
      final pose = profile(shoulder: p(230, 240), ear: p(250, 190));
      final base = shoulderAheadOfHip(frame(pose), leftNear)!;
      expect(
        shoulderAheadOfHip(frame(flipped(pose)), leftNear),
        closeTo(base, 1e-9),
      );
      expect(
        shoulderAheadOfHip(frame(moved(pose, k: 1.7, dx: -40)), leftNear),
        closeTo(base, 1e-9),
      );
    });

    test('is null when the hip is missing or facing is unknown', () {
      expect(
        shoulderAheadOfHip(frame(profile()..remove(Joint.leftHip)), leftNear),
        isNull,
      );
      expect(
        shoulderAheadOfHip(frame(profile()..remove(Joint.nose)), leftNear),
        isNull,
      );
    });
  });
}

/// [profile] with depth: left (near) shoulder and hip at z -100, right at
/// +100, so the D13 depth check passes with the left side near.
Map<Joint, Landmark> withDepth(Map<Joint, Landmark> pose) => {
  ...pose,
  for (final j in [Joint.leftShoulder, Joint.leftHip])
    if (pose[j] case final l?)
      j: Landmark(x: l.x, y: l.y, z: -100, likelihood: l.likelihood),
  Joint.rightShoulder: const Landmark(x: 190, y: 200, z: 100, likelihood: 1),
  Joint.rightHip: const Landmark(x: 190, y: 400, z: 100, likelihood: 1),
};

void issueTests() {
  group('postureFrameIssue', () {
    PostureFrameIssue? issue(Map<Joint, Landmark>? pose) =>
        postureFrameIssue(pose == null ? null : frame(pose), leftNear);

    test('is null for a measurable frame', () {
      expect(issue(withDepth(profile())), isNull);
    });

    test('reports no pose', () {
      expect(issue(null), PostureFrameIssue.noPose);
      expect(issue({}), PostureFrameIssue.noPose);
    });

    test('reports a hidden far side as depth unknown', () {
      final pose = withDepth(profile())
        ..[Joint.rightHip] = const Landmark(
          x: 190,
          y: 400,
          z: 100,
          likelihood: 0.2,
        );
      expect(issue(pose), PostureFrameIssue.depthUnknown);
      expect(issue(profile()), PostureFrameIssue.depthUnknown, reason: 'no z');
    });

    test('reports depth putting the other side nearest', () {
      expect(
        postureFrameIssue(frame(withDepth(profile())), rightNear),
        PostureFrameIssue.depthOtherSide,
      );
    });

    test('reports the first missing near-side point', () {
      expect(
        issue(withDepth(profile())..remove(Joint.nose)),
        PostureFrameIssue.noseMissing,
      );
      expect(
        issue(withDepth(profile())..remove(Joint.leftEar)),
        PostureFrameIssue.nearEarMissing,
      );
    });

    test('reports an unreadable facing direction', () {
      expect(
        issue(withDepth(profile(nose: p(241, 150)))),
        PostureFrameIssue.facingUnreadable,
      );
    });

    test('agrees with headAngle on every reported case', () {
      final poses = [
        withDepth(profile()),
        withDepth(profile(nose: p(241, 150))),
        withDepth(profile())..remove(Joint.leftEar),
      ];
      for (final pose in poses) {
        final f = frame(pose);
        expect(
          postureFrameIssue(f, leftNear) == null,
          headAngle(f, leftNear) != null,
        );
      }
    });
  });
}
