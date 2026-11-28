import 'dart:io';
import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

PoseFrame frame(int ms, Map<Joint, Landmark> landmarks) => PoseFrame(
  timestamp: Duration(milliseconds: ms),
  imageWidth: 480,
  imageHeight: 640,
  landmarks: landmarks,
);

Landmark at(double x, double y, {double likelihood = 1}) =>
    Landmark(x: x, y: y, likelihood: likelihood);

/// Interior angle at [b], in degrees, straight from landmark positions.
/// Kept local so this test does not depend on the geometry library.
double? angle(PoseFrame f, Joint a, Joint b, Joint c) {
  final pa = f.landmark(a), pb = f.landmark(b), pc = f.landmark(c);
  if (pa == null || pb == null || pc == null) return null;
  final v1x = pa.x - pb.x, v1y = pa.y - pb.y;
  final v2x = pc.x - pb.x, v2y = pc.y - pb.y;
  final n = math.sqrt(v1x * v1x + v1y * v1y) * math.sqrt(v2x * v2x + v2y * v2y);
  if (n == 0) return null;
  return math.acos(((v1x * v2x + v1y * v2y) / n).clamp(-1.0, 1.0)) *
      180 /
      math.pi;
}

/// Mean squared second difference between consecutive measurable values
/// (v[i] - 2 v[i-1] + v[i-2]): frame-to-frame jitter that smoothing should
/// reduce. Steady motion (a ramp) has none, so fast real movement, such as a
/// full wall slide, does not count as jitter. Replaced the mean squared step
/// on 28 Nov 2026: on the 28 Nov wall slide takes the shoulder-angle step
/// fell only to 0.72-0.84 of raw because most of the step was real arm
/// movement (developer agreed).
double meanSquaredJitter(List<double?> values) {
  var sum = 0.0;
  var n = 0;
  for (var i = 2; i < values.length; i++) {
    final a = values[i - 2], b = values[i - 1], c = values[i];
    if (a == null || b == null || c == null) continue;
    final d = c - 2 * b + a;
    sum += d * d;
    n++;
  }
  return sum / n;
}

void main() {
  group('LandmarkSmoother', () {
    test('first frame passes through unchanged', () {
      final s = LandmarkSmoother();
      final f = frame(0, {Joint.nose: at(10, 20)});
      expect(s.smooth(f), f);
    });

    test('alpha comes from elapsed time, not frame count', () {
      final s = LandmarkSmoother(timeConstant: Duration(milliseconds: 100));
      expect(
        s.alphaFor(Duration(milliseconds: 100)),
        closeTo(1 - math.exp(-1), 1e-12),
      );
      // Two 50 ms steps towards a constant target equal one 100 ms step.
      final a50 = s.alphaFor(Duration(milliseconds: 50));
      expect(
        1 - (1 - a50) * (1 - a50),
        closeTo(s.alphaFor(Duration(milliseconds: 100)), 1e-12),
      );
    });

    test('moves towards the new value by alpha', () {
      final s = LandmarkSmoother(timeConstant: Duration(milliseconds: 100));
      s.smooth(frame(0, {Joint.nose: at(0, 0)}));
      final out = s.smooth(frame(100, {Joint.nose: at(100, 50)}));
      final a = 1 - math.exp(-1);
      expect(out.landmarks[Joint.nose]!.x, closeTo(100 * a, 1e-9));
      expect(out.landmarks[Joint.nose]!.y, closeTo(50 * a, 1e-9));
    });

    test(
      'same step count, slower frame rate: same position at the same time',
      () {
        // 25 fps and 12.5 fps streams of the same step input agree at 80 ms.
        final fast = LandmarkSmoother(), slow = LandmarkSmoother();
        fast.smooth(frame(0, {Joint.nose: at(0, 0)}));
        slow.smooth(frame(0, {Joint.nose: at(0, 0)}));
        fast.smooth(frame(40, {Joint.nose: at(100, 0)}));
        final f = fast.smooth(frame(80, {Joint.nose: at(100, 0)}));
        final sl = slow.smooth(frame(80, {Joint.nose: at(100, 0)}));
        expect(
          f.landmarks[Joint.nose]!.x,
          closeTo(sl.landmarks[Joint.nose]!.x, 1e-9),
        );
      },
    );

    test('a long gap lets the new value dominate', () {
      final s = LandmarkSmoother();
      s.smooth(frame(0, {Joint.nose: at(0, 0)}));
      final out = s.smooth(frame(5000, {Joint.nose: at(100, 0)}));
      expect(out.landmarks[Joint.nose]!.x, closeTo(100, 1e-6));
    });

    test('keeps the current likelihood', () {
      final s = LandmarkSmoother();
      s.smooth(frame(0, {Joint.nose: at(0, 0, likelihood: 0.9)}));
      final out = s.smooth(frame(40, {Joint.nose: at(1, 1, likelihood: 0.6)}));
      expect(out.landmarks[Joint.nose]!.likelihood, 0.6);
    });

    test('low-likelihood and non-finite landmarks bypass and keep state', () {
      final s = LandmarkSmoother(timeConstant: Duration(milliseconds: 100));
      s.smooth(frame(0, {Joint.nose: at(0, 0)}));
      final low = at(500, 500, likelihood: 0.1);
      expect(s.smooth(frame(40, {Joint.nose: low})).landmarks[Joint.nose], low);
      final nan = at(double.nan, 0);
      expect(
        s.smooth(frame(60, {Joint.nose: nan})).landmarks[Joint.nose]!.x,
        isNaN,
      );
      // The next good value smooths from (0, 0) over the full 100 ms.
      final out = s.smooth(frame(100, {Joint.nose: at(100, 0)}));
      expect(
        out.landmarks[Joint.nose]!.x,
        closeTo(100 * (1 - math.exp(-1)), 1e-9),
      );
    });

    test(
      'a missing joint does not affect others; a no-pose frame stays empty',
      () {
        final s = LandmarkSmoother();
        s.smooth(frame(0, {Joint.nose: at(0, 0), Joint.leftEye: at(5, 5)}));
        final out = s.smooth(frame(40, {Joint.leftEye: at(5, 5)}));
        expect(out.landmarks.keys, [Joint.leftEye]);
        expect(s.smooth(frame(80, {})).landmarks, isEmpty);
      },
    );

    test('a non-finite z passes through and does not stick', () {
      final s = LandmarkSmoother(timeConstant: Duration(milliseconds: 100));
      Landmark z(double x, double z) =>
          Landmark(x: x, y: 0, z: z, likelihood: 1);
      s.smooth(frame(0, {Joint.nose: z(0, double.nan)}));
      final a = 1 - math.exp(-1);
      // x still smooths; z restarts from the first finite value.
      final first = s.smooth(frame(100, {Joint.nose: z(100, 10)}));
      expect(first.landmarks[Joint.nose]!.x, closeTo(100 * a, 1e-9));
      expect(first.landmarks[Joint.nose]!.z, 10);
      final nan = s.smooth(frame(200, {Joint.nose: z(100, double.nan)}));
      expect(nan.landmarks[Joint.nose]!.z, isNaN);
      // The NaN frame left the z state at 10, so z smooths from there.
      final next = s.smooth(frame(300, {Joint.nose: z(100, 20)}));
      expect(next.landmarks[Joint.nose]!.z, closeTo(10 + 10 * a, 1e-9));
    });

    test('a non-increasing timestamp restarts the joint', () {
      final s = LandmarkSmoother();
      s.smooth(frame(100, {Joint.nose: at(0, 0)}));
      final out = s.smooth(frame(100, {Joint.nose: at(50, 0)}));
      expect(out.landmarks[Joint.nose]!.x, 50);
    });

    test('zero time constant disables smoothing; negative is rejected', () {
      final s = LandmarkSmoother(timeConstant: Duration.zero);
      s.smooth(frame(0, {Joint.nose: at(0, 0)}));
      expect(
        s.smooth(frame(40, {Joint.nose: at(9, 9)})).landmarks[Joint.nose]!.x,
        9,
      );
      expect(
        () => LandmarkSmoother(timeConstant: Duration(milliseconds: -1)),
        throwsArgumentError,
      );
    });

    test('reset forgets state', () {
      final s = LandmarkSmoother();
      s.smooth(frame(0, {Joint.nose: at(0, 0)}));
      s.reset();
      expect(
        s.smooth(frame(40, {Joint.nose: at(9, 9)})).landmarks[Joint.nose]!.x,
        9,
      );
    });
  });

  // PP-3 acceptance: reduced frame-to-frame angle variance on recorded
  // fixtures, measured as jitter (mean squared second difference), on every
  // recorded fixture. In a side view only the near-side angles are checked:
  // the far arm and leg are hidden behind the body, are never measured, and
  // their landmarks jump (far shoulder on the 28 Nov split squat takes 2 and
  // 6: smoothed jitter 0.84 and 0.60 of raw). Near side per script as in
  // coaching_session_test.dart.
  group('PP-3 on recorded fixtures', () {
    const leftTriples = [
      (Joint.leftHip, Joint.leftKnee, Joint.leftAnkle),
      (Joint.leftHip, Joint.leftShoulder, Joint.leftElbow),
    ];
    const rightTriples = [
      (Joint.rightHip, Joint.rightKnee, Joint.rightAnkle),
      (Joint.rightHip, Joint.rightShoulder, Joint.rightElbow),
    ];
    const sideViewNear = {
      'split_squat_side_v1': Side.right,
      'split_squat_side_v2': Side.left,
    };
    final files =
        Directory('test/fixtures/recorded')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    for (final file in files) {
      test(file.uri.pathSegments.last, () {
        final fixture = PoseFixture.decode(file.readAsStringSync());
        final triples = switch (fixture.header.cameraView) {
          CameraView.side => switch (sideViewNear[fixture.labels.script.id] ??
              (throw StateError(
                'PP-3: no near side for script ${fixture.labels.script.id}',
              ))) {
            Side.left => leftTriples,
            Side.right => rightTriples,
          },
          CameraView.front => [...leftTriples, ...rightTriples],
        };
        final smoother = LandmarkSmoother();
        final smoothed = [for (final f in fixture.frames) smoother.smooth(f)];
        for (final (a, b, c) in triples) {
          final raw = meanSquaredJitter([
            for (final f in fixture.frames) angle(f, a, b, c),
          ]);
          final out = meanSquaredJitter([
            for (final f in smoothed) angle(f, a, b, c),
          ]);
          expect(
            out,
            lessThan(raw * 0.6),
            reason: '${b.name}: raw $raw, smoothed $out',
          );
        }
      });
    }
  });
}
