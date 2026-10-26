import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:posture_coach/platform/pose/frame_geometry.dart';
import 'package:posture_coach/platform/pose/mlkit_pose_converter.dart';

Pose pose(Map<PoseLandmarkType, (double, double)> points) => Pose(
  landmarks: {
    for (final MapEntry(:key, value: (x, y)) in points.entries)
      key: PoseLandmark(type: key, x: x, y: y, z: -3, likelihood: 0.8),
  },
);

const geometry = FrameGeometry(
  rotationDegrees: 0,
  uprightWidth: 480,
  uprightHeight: 640,
  bufferMirrored: false,
);

const mirrored = FrameGeometry(
  rotationDegrees: 0,
  uprightWidth: 480,
  uprightHeight: 640,
  bufferMirrored: true,
);

void main() {
  test('every ML Kit landmark type maps to the same-named Joint', () {
    final all = pose({for (final t in PoseLandmarkType.values) t: (1, 2)});
    final f = poseFrameFromMlKit(
      all,
      timestamp: Duration.zero,
      geometry: geometry,
    );
    expect(f.landmarks.keys.map((j) => j.name).toSet(), {
      for (final t in PoseLandmarkType.values) t.name,
    });
  });

  test('un-mirrored buffer passes coordinates and labels through', () {
    final f = poseFrameFromMlKit(
      pose({PoseLandmarkType.leftWrist: (100, 200)}),
      timestamp: const Duration(milliseconds: 5),
      geometry: geometry,
    );
    expect(f.timestamp, const Duration(milliseconds: 5));
    expect((f.imageWidth, f.imageHeight), (480, 640));
    expect(
      f.landmarks[Joint.leftWrist],
      const Landmark(x: 100, y: 200, z: -3, likelihood: 0.8),
    );
  });

  test('mirrored buffer: x flipped and left/right swapped', () {
    // In a mirrored selfie image the user's real left wrist appears on the
    // image left, and the detector labels it "right".
    final f = poseFrameFromMlKit(
      pose({
        PoseLandmarkType.rightWrist: (100, 200),
        PoseLandmarkType.leftWrist: (380, 210),
        PoseLandmarkType.nose: (240, 50),
      }),
      timestamp: Duration.zero,
      geometry: mirrored,
    );
    expect(f.landmarks[Joint.leftWrist]!.x, 380);
    expect(f.landmarks[Joint.leftWrist]!.y, 200);
    expect(f.landmarks[Joint.rightWrist]!.x, 100);
    expect(f.landmarks[Joint.rightWrist]!.y, 210);
    expect(f.landmarks[Joint.nose]!.x, 240);
  });

  test('mirrored conversion equals conversion of the un-mirrored image', () {
    // The same person seen by a non-mirrored camera.
    final direct = poseFrameFromMlKit(
      pose({
        PoseLandmarkType.leftShoulder: (300, 150),
        PoseLandmarkType.rightShoulder: (180, 155),
      }),
      timestamp: Duration.zero,
      geometry: geometry,
    );
    final viaMirror = poseFrameFromMlKit(
      pose({
        PoseLandmarkType.rightShoulder: (180, 150),
        PoseLandmarkType.leftShoulder: (300, 155),
      }),
      timestamp: Duration.zero,
      geometry: mirrored,
    );
    expect(viaMirror, direct);
  });

  test('oppositeSide swaps sides and keeps midline joints', () {
    expect(oppositeSide(Joint.leftFootIndex), Joint.rightFootIndex);
    expect(oppositeSide(Joint.rightEyeInner), Joint.leftEyeInner);
    expect(oppositeSide(Joint.nose), Joint.nose);
    for (final j in Joint.values) {
      expect(oppositeSide(oppositeSide(j)), j);
    }
  });
}
