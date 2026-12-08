import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import 'dataset_fixtures.dart';

// Sprint module D6: domain-gap measures between REHAB24-6 and the app's
// setting (pre-registration sections 5 and 8). Hand-made frames only; no
// dataset landmarks are committed (D50(f)).

final knee = JointAngle(const [
  BodyPoint.hip,
  BodyPoint.knee,
  BodyPoint.ankle,
], SideSelector.near);

final nearRight = MeasureContext(view: CameraView.side, nearSide: Side.right);

PoseFrame withLandmark(PoseFrame f, Joint j, Landmark? l) => PoseFrame(
  timestamp: f.timestamp,
  imageWidth: f.imageWidth,
  imageHeight: f.imageHeight,
  landmarks: {...f.landmarks}
    ..remove(j)
    ..addAll({j: ?l}),
);

Landmark lowLikelihood(Landmark l) =>
    Landmark(x: l.x, y: l.y, z: l.z, likelihood: 0.4);

void main() {
  group('pairMeasurement', () {
    test('pairs the measurement on frames with the same timestamp', () {
      final est = [sideFrame(0, 100), sideFrame(33, 120), sideFrame(66, 140)];
      final ref = [sideFrame(0, 90), sideFrame(33, 125), sideFrame(66, 140)];
      final p = pairMeasurement(
        estimate: est,
        reference: ref,
        measurement: knee,
        context: nearRight,
      );
      expect(p.n, 3);
      expect(p.differences[0], closeTo(10, 1e-6));
      expect(p.differences[1], closeTo(-5, 1e-6));
      expect(p.differences[2], closeTo(0, 1e-6));
      expect(p.medianAbsoluteDifference, closeTo(5, 1e-6));
      expect(p.medianDifference, closeTo(0, 1e-6));
    });

    test('leaves out frames the filter rejects, frames with no reference '
        'at that time, and frames not measurable in either source', () {
      final est = [
        sideFrame(0, 100),
        sideFrame(33, 100),
        sideFrame(66, 100),
        withLandmark(
          sideFrame(99, 100),
          Joint.rightKnee,
          lowLikelihood(sideFrame(99, 100).landmarks[Joint.rightKnee]!),
        ),
        sideFrame(132, 100),
      ];
      final ref = [
        sideFrame(0, 90),
        // Nothing at 33 ms.
        sideFrame(66, 90),
        sideFrame(99, 90),
        withLandmark(sideFrame(132, 90), Joint.rightAnkle, null),
      ];
      final p = pairMeasurement(
        estimate: est,
        reference: ref,
        measurement: knee,
        context: nearRight,
        include: (t) => t != const Duration(milliseconds: 66),
      );
      // Only 0 ms is left: 33 has no reference, 66 is filtered, 99 is
      // below the likelihood threshold, 132 has no reference ankle.
      expect(p.n, 1);
      expect(p.estimate.single, closeTo(100, 1e-6));
    });

    test('pools recordings and rejects unequal lists', () {
      final a = PairedMeasure([1, 2], [0, 0]);
      final b = PairedMeasure([10], [0]);
      final pooled = PairedMeasure.pooled([a, b]);
      expect(pooled.n, 3);
      expect(pooled.medianAbsoluteDifference, 2);
      expect(() => PairedMeasure([1], []), throwsArgumentError);
      expect(PairedMeasure([], []).medianAbsoluteDifference, isNull);
    });
  });

  group('lowLikelihoodShare', () {
    final needed = {Joint.rightHip, Joint.rightKnee, Joint.rightAnkle};

    test('counts a frame once when any needed joint is missing or below '
        'the threshold, and counts frames with no pose', () {
      final ok = sideFrame(0, 170);
      final lowKnee = withLandmark(
        sideFrame(33, 170),
        Joint.rightKnee,
        lowLikelihood(ok.landmarks[Joint.rightKnee]!),
      );
      final lowBoth = withLandmark(
        withLandmark(sideFrame(66, 170), Joint.rightAnkle, null),
        Joint.rightHip,
        lowLikelihood(ok.landmarks[Joint.rightHip]!),
      );
      final noPose = PoseFrame(
        timestamp: const Duration(milliseconds: 99),
        imageWidth: 480,
        imageHeight: 640,
        landmarks: const {},
      );
      // A far-side joint below the threshold does not count: not needed.
      final lowFar = withLandmark(
        sideFrame(132, 170),
        Joint.leftKnee,
        lowLikelihood(ok.landmarks[Joint.leftKnee]!),
      );
      final s = lowLikelihoodShare([
        ok,
        lowKnee,
        lowBoth,
        noPose,
        lowFar,
      ], needed);
      expect(s.frames, 5);
      expect(s.below, 3);
      expect(s.share, closeTo(0.6, 1e-9));
      expect(s.belowByJoint, {
        Joint.rightHip: 2,
        Joint.rightKnee: 2,
        Joint.rightAnkle: 2,
      });
    });

    test('likelihood exactly at the threshold is usable', () {
      final f = sideFrame(0, 170);
      final at = withLandmark(
        f,
        Joint.rightKnee,
        Landmark(
          x: f.landmarks[Joint.rightKnee]!.x,
          y: f.landmarks[Joint.rightKnee]!.y,
          likelihood: 0.5,
        ),
      );
      expect(lowLikelihoodShare([at], needed).below, 0);
    });

    test('the filter limits the frames, and pooling adds them up', () {
      final frames = [
        sideFrame(0, 170),
        withLandmark(sideFrame(33, 170), Joint.rightKnee, null),
      ];
      final first = lowLikelihoodShare(
        frames,
        needed,
        include: (t) => t == Duration.zero,
      );
      expect((first.frames, first.below), (1, 0));
      final all = lowLikelihoodShare(frames, needed);
      final pooled = LikelihoodShare.pooled([first, all]);
      expect((pooled.frames, pooled.below), (3, 1));
      expect(pooled.belowByJoint[Joint.rightKnee], 1);
      expect(LikelihoodShare.pooled([]).share, isNull);
    });
  });

  group('sideViewDepthCheck', () {
    test('agrees when depth gives the known near side, opposite when it '
        'gives the other, unknown when it cannot tell', () {
      // sideFrame: right shoulder and hip at z -50 (closer), left at +50.
      final flat = PoseFrame(
        timestamp: const Duration(milliseconds: 66),
        imageWidth: 480,
        imageHeight: 640,
        landmarks: {
          for (final MapEntry(:key, :value) in sideFrame(
            66,
            170,
          ).landmarks.entries)
            key: Landmark(x: value.x, y: value.y, likelihood: 1),
        },
      );
      final frames = [sideFrame(0, 170), sideFrame(33, 120), flat];
      final right = sideViewDepthCheck(frames, Side.right);
      expect((right.agree, right.opposite, right.unknown), (2, 0, 1));
      final left = sideViewDepthCheck(frames, Side.left);
      expect((left.agree, left.opposite, left.unknown), (0, 2, 1));
      final filtered = sideViewDepthCheck(
        frames,
        Side.right,
        include: (t) => t > Duration.zero,
      );
      expect(filtered.frames, 2);
      final pooled = DepthCheckCounts.pooled([right, left]);
      expect((pooled.agree, pooled.opposite, pooled.unknown), (2, 2, 2));
    });
  });

  group('repExtremes', () {
    // Knee angle over time: 170 standing at 0–1000 ms, rep 1 down to 90 at
    // 1500, back to 170 by 2000; 175 at 2100; rep 2 down to 100 at 2500.
    final angles = <int, double>{
      0: 160,
      400: 172,
      1000: 170,
      1200: 130,
      1500: 90,
      2000: 170,
      2100: 175,
      2300: 140,
      2500: 100,
      2800: 168,
    };
    final frames = [for (final e in angles.entries) sideFrame(e.key, e.value)];

    test('reads the lowest and highest value from the look-back before '
        'the rep to its end, never before the previous rep', () {
      final ex = repExtremes(
        frames: frames,
        measurement: knee,
        context: nearRight,
        windows: [
          (
            start: const Duration(milliseconds: 1200),
            end: const Duration(milliseconds: 2000),
          ),
          (
            start: const Duration(milliseconds: 2300),
            end: const Duration(milliseconds: 2800),
          ),
        ],
        lookback: const Duration(milliseconds: 1000),
      );
      // Rep 1 looks back to 200 ms: 172 at 400 counts, 160 at 0 does not.
      expect(ex[0].min, closeTo(90, 1e-6));
      expect(ex[0].max, closeTo(172, 1e-6));
      // Rep 2 would look back to 1300 ms but stops at rep 1's end (2000),
      // so 90 at 1500 does not count; 175 at 2100 does.
      expect(ex[1].min, closeTo(100, 1e-6));
      expect(ex[1].max, closeTo(175, 1e-6));
    });

    test('is null with no measurable frame and rejects overlapping reps', () {
      final ex = repExtremes(
        frames: frames,
        measurement: knee,
        context: nearRight,
        windows: [
          (
            start: const Duration(seconds: 10),
            end: const Duration(seconds: 11),
          ),
        ],
      );
      expect((ex.single.min, ex.single.max), (null, null));
      expect(
        () => repExtremes(
          frames: frames,
          measurement: knee,
          context: nearRight,
          windows: [
            (start: Duration.zero, end: const Duration(seconds: 2)),
            (
              start: const Duration(seconds: 1),
              end: const Duration(seconds: 3),
            ),
          ],
        ),
        throwsArgumentError,
      );
    });
  });

  group('rep windows', () {
    final splitSquat = ExerciseDefinition.fromJson(
      jsonDecode(
            File('../../assets/exercises/split_squat.json').readAsStringSync(),
          )
          as Map<String, Object?>,
    );

    test('goodRepWindows keeps the app reps the script marks without a '
        'fault, by position', () {
      final f = datasetSplitSquat(
        person: 2,
        set: EvaluationSet.tuning,
        reps: const [
          (bottom: 90, correct: true),
          (bottom: 115, correct: false),
          (bottom: 90, correct: true),
        ],
      );
      final windows = goodRepWindows(
        exercise: splitSquat,
        fixture: f,
        nearSide: Side.right,
      )!;
      expect(windows, hasLength(2));
      final labelled = f.labels.reps;
      // Each good window lies inside its labelled rep (labels are padded).
      expect(windows[0].start >= labelled[0].start, isTrue);
      expect(windows[0].end <= labelled[0].end, isTrue);
      expect(windows[1].start >= labelled[2].start, isTrue);
      expect(windows[1].end <= labelled[2].end, isTrue);
    });

    test('goodRepWindows is null when the app does not count the '
        "script's reps", () {
      // The middle rep is performed but excluded from the labels, so the
      // script has 2 reps and the app counts 3.
      final f = datasetSplitSquat(
        person: 2,
        set: EvaluationSet.tuning,
        reps: const [
          (bottom: 90, correct: true),
          (bottom: 90, correct: null),
          (bottom: 90, correct: true),
        ],
      );
      expect(
        goodRepWindows(exercise: splitSquat, fixture: f, nearSide: Side.right),
        isNull,
      );
    });

    test('labelledRepWindows picks reps by label', () {
      final f = datasetSplitSquat(
        person: 2,
        set: EvaluationSet.tuning,
        reps: const [
          (bottom: 90, correct: true),
          (bottom: 115, correct: false),
          (bottom: 90, correct: true),
        ],
      );
      final correct = labelledRepWindows(f, correct: true);
      expect(correct.map((w) => w.start), [
        f.labels.reps[0].start,
        f.labels.reps[2].start,
      ]);
      expect(labelledRepWindows(f, correct: false), hasLength(1));
    });
  });

  test('insideReps includes both ends', () {
    final reps = [
      LabelledRep(
        repetition: 1,
        start: const Duration(milliseconds: 100),
        end: const Duration(milliseconds: 200),
        correct: true,
      ),
    ];
    expect(insideReps(const Duration(milliseconds: 100), reps), isTrue);
    expect(insideReps(const Duration(milliseconds: 200), reps), isTrue);
    expect(insideReps(const Duration(milliseconds: 201), reps), isFalse);
    expect(insideReps(const Duration(milliseconds: 99), reps), isFalse);
  });

  test('quantile interpolates between order statistics', () {
    expect(quantile([4, 1, 3, 2], 0), 1);
    expect(quantile([4, 1, 3, 2], 1), 4);
    expect(quantile([4, 1, 3, 2], 0.5), 2.5);
    expect(quantile([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], 0.9), 10);
    expect(quantile([], 0.5), isNull);
    expect(() => quantile([1], 1.5), throwsArgumentError);
  });

  test('smoothAsApp smooths as the app does', () {
    final frames = [sideFrame(0, 170), sideFrame(33, 90)];
    final smoothed = smoothAsApp(frames);
    final app = LandmarkSmoother();
    final expected = [for (final f in frames) app.smooth(f)];
    final ankle = smoothed[1].landmarks[Joint.rightAnkle]!.x;
    expect(ankle, expected[1].landmarks[Joint.rightAnkle]!.x);
    // The second frame lags behind the raw ankle.
    expect(ankle, isNot(closeTo(frames[1].landmarks[Joint.rightAnkle]!.x, 1)));
  });
}
