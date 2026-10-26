import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

PoseFrame frame(Map<Joint, double> likelihoods) => PoseFrame(
  timestamp: Duration.zero,
  imageWidth: 100,
  imageHeight: 200,
  landmarks: {
    for (final MapEntry(:key, :value) in likelihoods.entries)
      key: Landmark(x: 1, y: 1, likelihood: value),
  },
);

Duration ms(int v) => Duration(milliseconds: v);

void main() {
  group('PoseStreamStats', () {
    test('empty session has no rates or fractions', () {
      final s = PoseStreamStats(trackedJoints: [Joint.leftHip]).summary();
      expect(s.processedFrames, 0);
      expect(s.meanFps, isNull);
      expect(s.minWindowFps, isNull);
      expect(s.latencyP50, isNull);
      expect(s.fractionAtLeast(Joint.leftHip, 0.5), isNull);
      expect(s.allTrackedFractionAtLeast(0.5), isNull);
      expect(s.toReport(), contains('ALL tracked'));
    });

    test('counts delivered, dropped and processed frames', () {
      final stats = PoseStreamStats(trackedJoints: [Joint.leftHip]);
      for (var i = 0; i <= 10; i++) {
        stats.recordDelivered(ms(i * 100));
      }
      stats
        ..recordDropped()
        ..recordDropped()
        ..recordProcessed(at: ms(50), latency: ms(30))
        ..recordProcessed(
          at: ms(150),
          latency: ms(40),
          frame: frame({Joint.leftHip: 0.9}),
        );
      final s = stats.summary();
      expect(s.deliveredFrames, 11);
      expect(s.droppedFrames, 2);
      expect(s.processedFrames, 2);
      expect(s.framesWithPose, 1);
      expect(s.duration, const Duration(seconds: 1));
      expect(s.cameraFps, closeTo(11, 1e-9));
      expect(s.meanFps, closeTo(2, 1e-9));
    });

    test('whole-second windows exclude the trailing partial second', () {
      final stats = PoseStreamStats(trackedJoints: const []);
      // 20 frames in second 0, 10 in second 1, 5 in partial second 2.
      for (var i = 0; i < 20; i++) {
        stats.recordProcessed(at: ms(i * 50), latency: ms(10));
      }
      for (var i = 0; i < 10; i++) {
        stats.recordProcessed(at: ms(1000 + i * 100), latency: ms(10));
      }
      for (var i = 0; i < 5; i++) {
        stats.recordProcessed(at: ms(2000 + i * 100), latency: ms(10));
      }
      final s = stats.summary();
      expect(s.windowFps, [20, 10]);
      expect(s.minWindowFps, 10);
      expect(s.p10WindowFps, 10);
    });

    test('a second with no processed frames counts as zero', () {
      final stats = PoseStreamStats(trackedJoints: const [])
        ..recordProcessed(at: ms(0), latency: ms(1))
        ..recordProcessed(at: ms(2500), latency: ms(1))
        ..recordProcessed(at: ms(3100), latency: ms(1));
      expect(stats.summary().windowFps, [1, 0, 1]);
    });

    test('timestamps earlier than the first are skipped, not thrown', () {
      // E.g. a clock that restarted mid-session.
      final stats = PoseStreamStats(trackedJoints: const [])
        ..recordProcessed(at: ms(9000), latency: ms(1))
        ..recordProcessed(at: ms(9500), latency: ms(1))
        ..recordProcessed(at: ms(100), latency: ms(1))
        ..recordProcessed(at: ms(10200), latency: ms(1));
      final s = stats.summary();
      expect(s.windowFps, [2]);
      expect(s.processedFrames, 4);
    });

    test('latency percentiles use nearest rank', () {
      final stats = PoseStreamStats(trackedJoints: const []);
      for (var i = 1; i <= 20; i++) {
        stats.recordProcessed(at: ms(i), latency: ms(i));
      }
      final s = stats.summary();
      expect(s.latencyP50, ms(10));
      expect(s.latencyP95, ms(19));
      expect(s.latencyMax, ms(20));
    });

    test('likelihood fractions use processed frames as denominator', () {
      final stats =
          PoseStreamStats(trackedJoints: [Joint.leftHip, Joint.rightHip])
            ..recordProcessed(
              at: ms(0),
              latency: ms(1),
              frame: frame({Joint.leftHip: 0.95, Joint.rightHip: 0.6}),
            )
            ..recordProcessed(
              at: ms(1),
              latency: ms(1),
              frame: frame({Joint.leftHip: 0.85, Joint.rightHip: 0.9}),
            )
            // Right hip missing: counts as 0.
            ..recordProcessed(
              at: ms(2),
              latency: ms(1),
              frame: frame({Joint.leftHip: 0.75}),
            )
            // No pose at all.
            ..recordProcessed(at: ms(3), latency: ms(1));
      final s = stats.summary();
      expect(s.fractionAtLeast(Joint.leftHip, 0.5), 0.75);
      expect(s.fractionAtLeast(Joint.leftHip, 0.8), 0.5);
      expect(s.fractionAtLeast(Joint.leftHip, 0.9), 0.25);
      expect(s.fractionAtLeast(Joint.rightHip, 0.5), 0.5);
      expect(s.fractionAtLeast(Joint.rightHip, 0.9), 0.25);
      // All tracked at once: frame 1 (min 0.6), frame 2 (min 0.85).
      expect(s.allTrackedFractionAtLeast(0.5), 0.5);
      expect(s.allTrackedFractionAtLeast(0.7), 0.25);
      expect(s.allTrackedFractionAtLeast(0.9), 0);
      expect(s.fractionAtLeast(Joint.nose, 0.5), isNull);
    });

    test('likelihood 1.0, out-of-range and NaN values land in valid bins', () {
      final stats = PoseStreamStats(trackedJoints: [Joint.nose])
        ..recordProcessed(
          at: ms(0),
          latency: ms(1),
          frame: frame({Joint.nose: 1}),
        )
        ..recordProcessed(
          at: ms(1),
          latency: ms(1),
          frame: frame({Joint.nose: 1.5}),
        )
        ..recordProcessed(
          at: ms(2),
          latency: ms(1),
          frame: frame({Joint.nose: double.nan}),
        )
        ..recordProcessed(
          at: ms(3),
          latency: ms(1),
          frame: frame({Joint.nose: -0.2}),
        );
      final s = stats.summary();
      expect(s.fractionAtLeast(Joint.nose, 0.95), 0.5);
      expect(s.fractionAtLeast(Joint.nose, 0), 1);
    });

    test('report contains aggregates only, no coordinates', () {
      final stats = PoseStreamStats(trackedJoints: [Joint.leftKnee])
        ..recordDelivered(ms(0))
        ..recordDelivered(ms(1000))
        ..recordProcessed(
          at: ms(0),
          latency: ms(25),
          frame: frame({Joint.leftKnee: 0.9}),
        );
      final report = stats.summary().toReport();
      expect(report, contains('leftKnee: 100% / 100% / 100% / 100%'));
      expect(report, contains('p50=25.0'));
      expect(report, isNot(contains('x:')));
    });
  });
}
