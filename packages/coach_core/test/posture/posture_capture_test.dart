import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

Landmark p(double x, double y) => Landmark(x: x, y: y, likelihood: 1);

final leftNear = MeasureContext(view: CameraView.side, nearSide: Side.left);

/// Left side near, facing image-right, torso 200 px. The ear sits [forward]
/// px ahead of and 40 px above the shoulder.
PoseFrame pose(Duration at, {double forward = 40}) => PoseFrame(
  timestamp: at,
  imageWidth: 480,
  imageHeight: 640,
  landmarks: {
    Joint.nose: p(200 + forward + 40, 150),
    Joint.leftEar: p(200 + forward, 160),
    Joint.leftShoulder: p(200, 200),
    Joint.leftHip: p(200, 400),
  },
);

Duration ms(int v) => Duration(milliseconds: v);

void main() {
  checkTests();

  group('CaptureSummary', () {
    List<double?> values(int measurable, {int missing = 0}) => [
      for (var i = 0; i < measurable; i++) 50.0 + i,
      for (var i = 0; i < missing; i++) null,
    ];

    test('takes the median of the measurable frames', () {
      final odd = CaptureSummary.of([...values(11), null, null]);
      expect(odd.median, 55);
      expect(odd.frames, 13);
      expect(odd.measurable, 11);
      final even = CaptureSummary.of(values(12).reversed);
      expect(even.median, 55.5);
    });

    test('ignores an outlier frame', () {
      final s = CaptureSummary.of([for (var i = 0; i < 11; i++) 50.0, 170.0]);
      expect(s.median, 50);
    });

    test('reports the sample SD between frames', () {
      final s = CaptureSummary.of([
        for (var i = 0; i < 5; i++) ...[48.0, 52.0],
      ]);
      // Ten values, mean 50, each 2 away: sqrt(10 * 4 / 9).
      expect(s.sd, closeTo(math.sqrt(40 / 9), 1e-12));
    });

    test('is unusable below the minimum measurable frames', () {
      final s = CaptureSummary.of(
        values(CaptureSummary.minMeasurableFrames - 1),
      );
      expect(s.usable, isFalse);
      expect(s.median, isNull);
      expect(s.sd, isNull);
      expect(
        CaptureSummary.of(values(CaptureSummary.minMeasurableFrames)).usable,
        isTrue,
      );
    });

    test('is unusable when fewer than half the frames are measurable', () {
      expect(CaptureSummary.of(values(20, missing: 21)).usable, isFalse);
      expect(CaptureSummary.of(values(20, missing: 20)).usable, isTrue);
    });

    test('is unusable with no frames', () {
      expect(CaptureSummary.of(const []).usable, isFalse);
    });
  });

  group('PostureCapture', () {
    test('collects frames for the duration from the first frame', () {
      final c = PostureCapture(context: leftNear);
      // 30 fps from 5 s: frames at 5000 ms .. 7966 ms are inside 3 s.
      var t = 5000;
      while (!c.add(ms(t), pose(ms(t)))) {
        t += 33;
      }
      expect(t, 8003, reason: 'the first frame at or after 3 s ends it');
      expect(c.isComplete, isTrue);
      final r = c.result();
      expect(r.headAngle.frames, 91);
      expect(r.headAngle.median, closeTo(45, 1e-9));
      expect(r.shoulderAheadOfHip.median, 0);
    });

    test('ignores frames after completion', () {
      final c = PostureCapture(context: leftNear, duration: ms(100));
      for (var t = 0; t < 100; t += 10) {
        c.add(ms(t), pose(ms(t)));
      }
      expect(c.add(ms(100), pose(ms(100), forward: 0)), isTrue);
      c.add(ms(110), pose(ms(110), forward: 0));
      expect(c.result().headAngle.frames, 10);
      expect(c.result().headAngle.median, closeTo(45, 1e-9));
    });

    test('counts no-pose frames as unmeasurable', () {
      final c = PostureCapture(context: leftNear, duration: ms(1000));
      for (var t = 0; t < 1000; t += 20) {
        c.add(ms(t), t % 40 == 0 ? pose(ms(t)) : null);
      }
      final r = c.result().headAngle;
      expect(r.frames, 50);
      expect(r.measurable, 25);
      expect(r.usable, isTrue);
    });

    test('ignores a frame earlier than the first', () {
      final c = PostureCapture(context: leftNear, duration: ms(100));
      c.add(ms(50), pose(ms(50)));
      expect(c.add(ms(10), pose(ms(10))), isFalse);
      expect(c.result().headAngle.frames, 1);
    });

    test('rejects a non-positive duration', () {
      expect(
        () => PostureCapture(context: leftNear, duration: Duration.zero),
        throwsArgumentError,
      );
    });
  });

  group('RepeatabilitySummary', () {
    test('summarises repeated captures', () {
      final s = RepeatabilitySummary.of([50, 52, 54])!;
      expect(s.n, 3);
      expect(s.mean, closeTo(52, 1e-12));
      expect(s.sd, closeTo(2, 1e-12));
      expect(s.min, 50);
      expect(s.max, 54);
      expect(s.range, 4);
      // 1.96 x sqrt(2) x 2.
      expect(s.mdc95, closeTo(5.5437, 1e-4));
    });

    test('has no noise for identical captures', () {
      final s = RepeatabilitySummary.of([47.5, 47.5])!;
      expect(s.sd, 0);
      expect(s.mdc95, 0);
    });

    test('needs at least two captures', () {
      expect(RepeatabilitySummary.of(const []), isNull);
      expect(RepeatabilitySummary.of(const [50]), isNull);
    });
  });
}

PostureCaptureResult result(List<double?> head, List<double?> shoulder) =>
    PostureCaptureResult(
      headAngle: CaptureSummary.of(head),
      shoulderAheadOfHip: CaptureSummary.of(shoulder),
    );

List<double?> steady(double v) => List.filled(20, v);

void checkTests() {
  group('PostureCheck', () {
    test('averages the captures', () {
      final check = PostureCheck([
        result(steady(70), steady(-0.08)),
        result(steady(71), steady(-0.06)),
        result(steady(69.5), steady(-0.07)),
      ]);
      expect(check.headAngle, closeTo(70.1667, 1e-4));
      expect(check.shoulderAheadOfHip, closeTo(-0.07, 1e-12));
      expect(check.usableCaptures, 3);
    });

    test('has no value unless every capture is usable', () {
      final check = PostureCheck([
        result(steady(70), steady(-0.08)),
        result(List.filled(20, null), List.filled(20, null)),
        result(steady(69), steady(-0.07)),
      ]);
      expect(check.headAngle, isNull);
      expect(check.shoulderAheadOfHip, isNull);
      expect(check.usableCaptures, 2);
    });

    test('averages any number of captures', () {
      final two = PostureCheck([
        result(steady(70), steady(-0.08)),
        result(steady(73), steady(-0.02)),
      ]);
      expect(two.headAngle, closeTo(71.5, 1e-12));
      expect(two.shoulderAheadOfHip, closeTo(-0.05, 1e-12));
    });

    test('needs at least one capture', () {
      expect(() => PostureCheck(const []), throwsArgumentError);
    });
  });
}
