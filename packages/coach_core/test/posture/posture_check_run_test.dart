import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'posture_measures_test.dart' show flipped, frame, p, profile, withDepth;

/// A plausible left-near side view (45 degree head angle).
Map<Joint, Landmark> good() => withDepth(profile());

/// [pose] rotated 180 degrees in the 480 x 640 image, depth kept.
Map<Joint, Landmark> rotated(Map<Joint, Landmark> pose) => {
  for (final MapEntry(:key, :value) in pose.entries)
    key: Landmark(
      x: 480 - value.x,
      y: 640 - value.y,
      z: value.z,
      likelihood: value.likelihood,
    ),
};

/// Feeds [pose] (null: no pose) every 40 ms for [seconds], then one frame
/// past the end; returns the run's outcome.
PostureCaptureOutcome run(
  Map<Joint, Landmark>? Function(int i) pose, {
  Side near = Side.left,
  double seconds = 3,
}) {
  final r = PostureCaptureRun(nearSide: near);
  var i = 0;
  for (; i * 40 < seconds * 1000; i++) {
    final pz = pose(i);
    expect(
      r.add(Duration(milliseconds: i * 40), pz == null ? null : frame(pz)),
      isFalse,
    );
  }
  expect(r.add(Duration(milliseconds: i * 40), null), isTrue);
  expect(r.isComplete, isTrue);
  return r.outcome();
}

void main() {
  test('a steady plausible side view is accepted with both measures', () {
    final out = run((_) => good());
    expect(out, isA<PostureCaptureAccepted>());
    final result = (out as PostureCaptureAccepted).result;
    expect(result.headAngle.median, closeTo(45, 1e-9));
    expect(result.shoulderAheadOfHip.median, closeTo(0, 1e-9));
    expect(result.headAngle.frames, 75);
  });

  test('an upside-down phone is refused, even though its frames measure '
      '(head below hips)', () {
    final out = run((_) => rotated(good()));
    expect(out, isA<PostureCaptureRetake>());
    expect(
      (out as PostureCaptureRetake).reason,
      PostureRetakeReason.phoneUpsideDown,
    );
  });

  test('a few inverted frames among upright ones do not refuse', () {
    final out = run((i) => i % 4 == 0 ? rotated(good()) : good());
    expect(out, isA<PostureCaptureAccepted>());
  });

  test('the other side towards the phone is not side-on', () {
    final out = run((_) => good(), near: Side.right);
    expect((out as PostureCaptureRetake).reason, PostureRetakeReason.notSideOn);
  });

  test('frames without depth (implausible) are not side-on', () {
    final out = run((_) => profile());
    expect((out as PostureCaptureRetake).reason, PostureRetakeReason.notSideOn);
  });

  test('nobody in the picture is not in the picture', () {
    final out = run((_) => null);
    expect(
      (out as PostureCaptureRetake).reason,
      PostureRetakeReason.notInPicture,
    );
  });

  test('a missing near ear is not in the picture', () {
    final out = run((_) => withDepth(profile(ear: p(240, 160, 0.1))));
    expect(
      (out as PostureCaptureRetake).reason,
      PostureRetakeReason.notInPicture,
    );
  });

  test('a mirrored pose (facing the other way) is still measured', () {
    // Facing image-left with the same body: the depth check still puts
    // the left side nearest, so the head angle reads the same.
    final pose = withDepth(flipped(profile()));
    final out = run((_) => pose);
    expect(
      (out as PostureCaptureAccepted).result.headAngle.median,
      closeTo(45, 1e-9),
    );
  });

  test('issues are counted per unmeasured frame', () {
    final r = PostureCaptureRun(nearSide: Side.left);
    r
      ..add(Duration.zero, null)
      ..add(const Duration(milliseconds: 40), frame(good()))
      ..add(const Duration(milliseconds: 80), frame(profile()));
    expect(r.issues, {
      PostureFrameIssue.noPose: 1,
      PostureFrameIssue.depthUnknown: 1,
    });
    expect(r.latestFrame, isNull, reason: 'the last frame failed the gate');
  });
}
