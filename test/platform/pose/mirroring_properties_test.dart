/// Property tests for front-camera mirroring in the ML Kit adapter
/// (PP-4, D14).
///
/// A mirrored buffer flips x and makes the detector swap left and right.
/// The adapter undoes both once. Mirroring is its own inverse, so for any
/// scene, converting the detector output of the mirrored buffer must give
/// the same [PoseFrame] as converting the output of the un-mirrored buffer.
/// Equal landmarks give equal angles, so no separate angle check is needed.
/// `mlkit_pose_converter_test.dart` checks this for one hand-written pose;
/// this test checks generated poses with random joints, positions
/// (including fractional and off-image) and image widths.
///
/// Generation uses a seeded [Random], so every run checks the same cases
/// and a failure names the case.
library;

import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:posture_coach/platform/pose/frame_geometry.dart';
import 'package:posture_coach/platform/pose/mlkit_pose_converter.dart';

const _cases = 500;
const _seeds = [1, 2, 3, 4];

/// Pixels; `w - (w - x)` is not always exactly `x` in floating point.
const _tolerance = 1e-9;

final _typeByName = PoseLandmarkType.values.asNameMap();

/// The ML Kit type for the other side of the body. Written here from the
/// type names, not with the adapter's `oppositeSide`, so a wrong side swap
/// in the adapter cannot also be in the expected result.
PoseLandmarkType _opposite(PoseLandmarkType t) {
  final n = t.name;
  final swapped = n.startsWith('left')
      ? 'right${n.substring(4)}'
      : n.startsWith('right')
      ? 'left${n.substring(5)}'
      : n;
  return _typeByName[swapped]!;
}

/// A random scene as an un-mirrored camera's detector reports it.
Pose _scene(math.Random r, int width) => Pose(
  landmarks: {
    for (final t in PoseLandmarkType.values)
      if (r.nextInt(4) != 0)
        t: PoseLandmark(
          type: t,
          x: r.nextDouble() * width * 1.4 - width * 0.2,
          y: r.nextDouble() * 900 - 100,
          z: r.nextDouble() * 200 - 100,
          likelihood: r.nextDouble(),
        ),
  },
);

/// What the detector reports for the same scene in a mirrored buffer: x
/// flipped and each point labelled as the other side.
Pose _mirrorBuffer(Pose p, int width) => Pose(
  landmarks: {
    for (final l in p.landmarks.values)
      _opposite(l.type): PoseLandmark(
        type: _opposite(l.type),
        x: width - l.x,
        y: l.y,
        z: l.z,
        likelihood: l.likelihood,
      ),
  },
);

FrameGeometry _geometry(int width, {required bool mirrored}) => FrameGeometry(
  rotationDegrees: 0,
  uprightWidth: width,
  uprightHeight: 640,
  bufferMirrored: mirrored,
);

void _forCases(void Function(math.Random r, String id) check) {
  for (final seed in _seeds) {
    final r = math.Random(seed);
    for (var i = 0; i < _cases; i++) {
      check(r, 'seed $seed case $i');
    }
  }
}

void main() {
  test('a mirrored buffer converts to the same frame as the un-mirrored '
      'one', () {
    _forCases((r, id) {
      final width = 240 + r.nextInt(1800);
      final scene = _scene(r, width);
      final direct = poseFrameFromMlKit(
        scene,
        timestamp: Duration.zero,
        geometry: _geometry(width, mirrored: false),
      );
      final viaMirror = poseFrameFromMlKit(
        _mirrorBuffer(scene, width),
        timestamp: Duration.zero,
        geometry: _geometry(width, mirrored: true),
      );
      expect(
        viaMirror.landmarks.keys.toSet(),
        direct.landmarks.keys.toSet(),
        reason: id,
      );
      for (final MapEntry(key: j, value: want) in direct.landmarks.entries) {
        final got = viaMirror.landmarks[j]!;
        final reason = '$id ${j.name}, width $width';
        expect(got.x, closeTo(want.x, _tolerance), reason: reason);
        expect(
          (got.y, got.z, got.likelihood),
          (want.y, want.z, want.likelihood),
          reason: reason,
        );
      }
    });
  });
}
