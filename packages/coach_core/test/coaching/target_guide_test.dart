import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'shipped_exercises.dart';

Landmark p(double x, double y, [double likelihood = 1]) =>
    Landmark(x: x, y: y, likelihood: likelihood);

PoseFrame frame(Map<Joint, Landmark> landmarks) => PoseFrame(
  timestamp: Duration.zero,
  imageWidth: 480,
  imageHeight: 640,
  landmarks: landmarks,
);

Measurement m(Map<String, Object?> json) => Measurement.fromJson(json);

const _wristOffset = {
  'type': 'verticalOffset',
  'points': ['shoulder', 'wrist'],
  'side': 'mean',
};
const _kneeAngle = {
  'type': 'jointAngle',
  'points': ['hip', 'knee', 'ankle'],
  'side': 'near',
};

/// A per-rep rule in the shipped format; [threshold] null disables it.
FormRule rule(
  String id,
  Map<String, Object?> measurement, {
  required String evaluation,
  required String comparison,
  required double? threshold,
  String status = 'provisional',
}) => FormRule.fromJson({
  'id': id,
  'evaluation': evaluation,
  'activePhases': ['descending', 'bottom', 'ascending'],
  'measurement': measurement,
  'comparison': comparison,
  'threshold': threshold,
  'priority': 1,
  'cue': 'c',
  'highlight': <Object?>[],
  'status': status,
  'source': 'test',
});

ExerciseDefinition reps({
  required Map<String, Object?> driver,
  required Direction direction,
  required double top,
  required double bottom,
  List<FormRule> rules = const [],
  CameraView view = CameraView.front,
}) => ExerciseDefinition(
  id: 'test_exercise',
  cameraView: view,
  movement: RepCycle(
    driver: m(driver),
    direction: direction,
    topLevel: top,
    bottomLevel: bottom,
    status: ThresholdStatus.provisional,
    source: 'test',
  ),
  rules: rules,
  cues: const {'c': 'Cue.'},
);

ExerciseDefinition wallSlide({List<FormRule> rules = const []}) => reps(
  driver: _wristOffset,
  direction: Direction.increasing,
  top: 1.05,
  bottom: 1.35,
  rules: rules,
);

ExerciseDefinition splitSquat({List<FormRule> rules = const []}) => reps(
  driver: _kneeAngle,
  direction: Direction.decreasing,
  top: 129,
  bottom: 125,
  rules: rules,
  view: CameraView.side,
);

final front = MeasureContext(view: CameraView.front);
final sideLeftNear = MeasureContext(view: CameraView.side, nearSide: Side.left);

/// Front view as the adapter gives it: the user's left shoulder at the
/// larger image x (facing the camera, not mirrored for display). Shoulders
/// 100 px apart at y 200, so body size 100.
Map<Joint, Landmark> frontPose({
  double leftWristY = 70,
  double rightWristY = 60,
}) => {
  Joint.leftShoulder: p(300, 200),
  Joint.rightShoulder: p(200, 200),
  Joint.leftWrist: p(350, leftWristY),
  Joint.rightWrist: p(150, rightWristY),
};

/// Side view, left side near, torso 200 px: the left knee at 90 degrees
/// when [bent], straight (180) otherwise.
Map<Joint, Landmark> sidePose({bool bent = true}) => {
  Joint.leftShoulder: p(240, 100),
  Joint.leftHip: p(240, 300),
  Joint.leftKnee: p(340, 300),
  Joint.leftAnkle: bent ? p(340, 450) : p(440, 300),
};

void main() {
  group('goodRepTarget', () {
    test('shipped split squat: tightened to partial_depth (110)', () async {
      final table = await loadShipped();
      expect(goodRepTarget(table.exercises['split_squat']!), 110);
    });

    test('shipped wall slide: bottom level (1.35), no depth rule', () async {
      final table = await loadShipped();
      expect(goodRepTarget(table.exercises['wall_slide']!), 1.35);
    });

    test('a hold has no target', () {
      final hold = ExerciseDefinition(
        id: 'hold',
        cameraView: CameraView.front,
        movement: HoldDefinition(
          driver: m(_wristOffset),
          comparison: Comparison.greaterThan,
          level: 1,
          status: ThresholdStatus.provisional,
          source: 'test',
        ),
      );
      expect(goodRepTarget(hold), isNull);
    });

    test('decreasing driver: the smaller of bottom level and depth rule', () {
      final deeper = rule(
        'deep',
        _kneeAngle,
        evaluation: 'repMinimum',
        comparison: 'greaterThan',
        threshold: 110,
      );
      final shallower = rule(
        'shallow',
        _kneeAngle,
        evaluation: 'repMinimum',
        comparison: 'greaterThan',
        threshold: 127,
      );
      expect(goodRepTarget(splitSquat(rules: [deeper])), 110);
      // A rule looser than the bottom level never moves the target back.
      expect(goodRepTarget(splitSquat(rules: [shallower])), 125);
      // Several depth rules: the tightest wins, whatever the order.
      expect(goodRepTarget(splitSquat(rules: [shallower, deeper])), 110);
    });

    test('increasing driver: the larger of bottom level and depth rule', () {
      final higher = rule(
        'higher',
        _wristOffset,
        evaluation: 'repMaximum',
        comparison: 'lessThan',
        threshold: 1.5,
      );
      final lower = rule(
        'lower',
        _wristOffset,
        evaluation: 'repMaximum',
        comparison: 'lessThan',
        threshold: 1.2,
      );
      expect(goodRepTarget(wallSlide(rules: [higher])), 1.5);
      expect(goodRepTarget(wallSlide(rules: [lower])), 1.35);
    });

    test('disabled rules are ignored', () {
      final noThreshold = rule(
        'off',
        _kneeAngle,
        evaluation: 'repMinimum',
        comparison: 'greaterThan',
        threshold: null,
      );
      final notMeasurable = rule(
        'nm',
        _kneeAngle,
        evaluation: 'repMinimum',
        comparison: 'greaterThan',
        threshold: 100,
        status: 'not_measurable_in_view',
      );
      expect(
        goodRepTarget(splitSquat(rules: [noThreshold, notMeasurable])),
        125,
      );
    });

    test('only depth rules tighten (developer, 4 Dec)', () {
      // On a decreasing driver: a repMaximum rule (not straightening fully)
      // and a repMinimum rule with the other comparison are not depth rules.
      final notStraight = rule(
        'not_straight',
        _kneeAngle,
        evaluation: 'repMaximum',
        comparison: 'lessThan',
        threshold: 100,
      );
      final tooDeep = rule(
        'too_deep',
        _kneeAngle,
        evaluation: 'repMinimum',
        comparison: 'lessThan',
        threshold: 100,
      );
      expect(goodRepTarget(splitSquat(rules: [notStraight, tooDeep])), 125);
      // On an increasing driver: repMinimum, and repMaximum with greaterThan.
      final startLow = rule(
        'start_low',
        _wristOffset,
        evaluation: 'repMinimum',
        comparison: 'greaterThan',
        threshold: 1.6,
      );
      final tooHigh = rule(
        'too_high',
        _wristOffset,
        evaluation: 'repMaximum',
        comparison: 'greaterThan',
        threshold: 1.6,
      );
      expect(goodRepTarget(wallSlide(rules: [startLow, tooHigh])), 1.35);
    });

    test('a frame rule on the driver does not tighten', () {
      final frameRule = FormRule.fromJson({
        'id': 'frame_rule',
        'evaluation': 'frame',
        'activePhases': ['bottom'],
        'measurement': _kneeAngle,
        'comparison': 'greaterThan',
        'threshold': 100.0,
        'minDurationMs': 200.0,
        'priority': 1,
        'cue': 'c',
        'highlight': <Object?>[],
        'status': 'provisional',
        'source': 'test',
      });
      expect(goodRepTarget(splitSquat(rules: [frameRule])), 125);
    });

    test('a rule on another measurement does not tighten', () {
      final cases = <Map<String, Object?>>[
        // Other side selector (compared as written).
        {
          'type': 'jointAngle',
          'points': ['hip', 'knee', 'ankle'],
          'side': 'left',
        },
        // Other points, and the same points in another order.
        {
          'type': 'jointAngle',
          'points': ['shoulder', 'hip', 'knee'],
          'side': 'near',
        },
        {
          'type': 'jointAngle',
          'points': ['ankle', 'knee', 'hip'],
          'side': 'near',
        },
        // Other type.
        {
          'type': 'segmentTilt',
          'points': ['hip', 'knee'],
          'side': 'near',
        },
      ];
      for (final measurement in cases) {
        final r = rule(
          'other',
          measurement,
          evaluation: 'repMinimum',
          comparison: 'greaterThan',
          threshold: 100,
        );
        expect(
          goodRepTarget(splitSquat(rules: [r])),
          125,
          reason: '$measurement',
        );
      }
    });
  });

  group('targetGuide, verticalOffset driver (wall slide)', () {
    // Target 1.35 shoulder widths, body size 100: the line sits 135 px
    // above the mean shoulder y (200), at y 65.
    test('line at mean shoulder y minus target × body size', () {
      final g = targetGuide(wallSlide(), front, frame(frontPose()))!;
      expect(g, isA<TargetLine>());
      final line = g as TargetLine;
      expect(line.y, closeTo(65, 1e-9));
      expect(line.target, 1.35);
    });

    test('spans every measured point, plus 0.25 body size each end', () {
      // Points read: shoulders at x 200 and 300, wrists at 150 and 350.
      final line =
          targetGuide(wallSlide(), front, frame(frontPose()))! as TargetLine;
      expect(line.left, closeTo(150 - 25, 1e-9));
      expect(line.right, closeTo(350 + 25, 1e-9));
    });

    test('uses landmark coordinates as given, never mirrored again', () {
      // The same pose with the user's left at the smaller image x. The
      // guide follows the landmarks: nothing in coach_core flips x.
      final swapped = frame({
        Joint.leftShoulder: p(200, 200),
        Joint.rightShoulder: p(300, 200),
        Joint.leftWrist: p(120, 70),
        Joint.rightWrist: p(330, 60),
      });
      final line = targetGuide(wallSlide(), front, swapped)! as TargetLine;
      expect(line.left, closeTo(120 - 25, 1e-9));
      expect(line.right, closeTo(330 + 25, 1e-9));
      expect(line.y, closeTo(65, 1e-9));
    });

    test('reached once the current value is at or past the target', () {
      // Mean wrist y 65 → current exactly 1.35.
      TargetLine at(double wristY) =>
          targetGuide(
                wallSlide(),
                front,
                frame(frontPose(leftWristY: wristY, rightWristY: wristY)),
              )!
              as TargetLine;
      expect(at(70).current, closeTo(1.30, 1e-9));
      expect(at(70).reached, isFalse);
      expect(at(65).reached, isTrue);
      expect(at(50).current, closeTo(1.50, 1e-9));
      expect(at(50).reached, isTrue);
    });

    test('mean driver: line from the mean of both shoulders', () {
      // Shoulders at y 190 and 210 (mean 200); body size √(100² + 20²).
      final pose = frame({
        ...frontPose(),
        Joint.leftShoulder: p(300, 190),
        Joint.rightShoulder: p(200, 210),
      });
      final line = targetGuide(wallSlide(), front, pose)! as TargetLine;
      final size = 101.9803902718557;
      expect(line.y, closeTo(200 - 1.35 * size, 1e-9));
    });

    test('a driver with no sided point reads as left, never throws', () {
      final noseOnly = reps(
        driver: {
          'type': 'verticalOffset',
          'points': ['nose', 'nose'],
        },
        direction: Direction.increasing,
        top: -0.1,
        bottom: 0.1,
      );
      final pose = frame({...frontPose(), Joint.nose: p(250, 100)});
      final line = targetGuide(noseOnly, front, pose)! as TargetLine;
      // Offset 0 (nose above nose); target 0.1 → 10 px above the nose.
      expect(line.y, closeTo(90, 1e-9));
      expect(line.reached, isFalse);
    });

    test('one-sided driver uses that side only', () {
      final leftOnly = reps(
        driver: {
          'type': 'verticalOffset',
          'points': ['shoulder', 'wrist'],
          'side': 'left',
        },
        direction: Direction.increasing,
        top: 1.05,
        bottom: 1.35,
      );
      final pose = frame(
        {
          ...frontPose(),
          Joint.leftShoulder: p(300, 210),
          // Right wrist missing: not read by a left-side driver.
        }..remove(Joint.rightWrist),
      );
      final line = targetGuide(leftOnly, front, pose)! as TargetLine;
      // Body size: shoulders (300,210)–(200,200) = √10100.
      final size = 100.4987562112089;
      expect(line.y, closeTo(210 - 1.35 * size, 1e-9));
      expect(line.left, closeTo(300 - 0.25 * size, 1e-9));
      expect(line.right, closeTo(350 + 0.25 * size, 1e-9));
    });

    test('null when not measurable this frame', () {
      final missingWrist = frontPose()..remove(Joint.rightWrist);
      final lowLikelihood = frontPose()..[Joint.leftWrist] = p(350, 70, 0.1);
      final zeroBodySize = frontPose()..[Joint.rightShoulder] = p(300, 200);
      for (final pose in [missingWrist, lowLikelihood, zeroBodySize]) {
        expect(targetGuide(wallSlide(), front, frame(pose)), isNull);
      }
    });
  });

  group('targetGuide, jointAngle driver (split squat)', () {
    test('arc at the vertex with both outer points', () {
      final g = targetGuide(splitSquat(), sideLeftNear, frame(sidePose()))!;
      expect(g, isA<TargetArc>());
      final arc = g as TargetArc;
      expect(arc.vertex, const ImagePoint(340, 300));
      expect(arc.from, const ImagePoint(240, 300));
      expect(arc.to, const ImagePoint(340, 450));
      expect(arc.current, closeTo(90, 1e-9));
      expect(arc.target, 125);
      expect(arc.reached, isTrue);
    });

    test('reached only at or below the target angle', () {
      final straight =
          targetGuide(splitSquat(), sideLeftNear, frame(sidePose(bent: false)))!
              as TargetArc;
      expect(straight.current, closeTo(180, 1e-9));
      expect(straight.reached, isFalse);

      // A depth rule at exactly the current angle (90): at target is reached.
      final deep = rule(
        'partial_depth',
        _kneeAngle,
        evaluation: 'repMinimum',
        comparison: 'greaterThan',
        threshold: 90,
      );
      final atTarget =
          targetGuide(
                splitSquat(rules: [deep]),
                sideLeftNear,
                frame(sidePose()),
              )!
              as TargetArc;
      expect(atTarget.target, 90);
      expect(atTarget.reached, isTrue, reason: 'exactly at target');
    });

    test('shipped split squat on the hand-built pose', () async {
      final table = await loadShipped();
      final arc =
          targetGuide(
                table.exercises['split_squat']!,
                sideLeftNear,
                frame(sidePose()),
              )!
              as TargetArc;
      expect(arc.target, 110);
      expect(arc.reached, isTrue);
    });

    test('null when not measurable this frame', () {
      final missingKnee = sidePose()..remove(Joint.leftKnee);
      final lowAnkle = sidePose()..[Joint.leftAnkle] = p(340, 450, 0.1);
      final zeroSegment = sidePose()..[Joint.leftAnkle] = p(340, 300);
      for (final pose in [missingKnee, lowAnkle, zeroSegment]) {
        expect(targetGuide(splitSquat(), sideLeftNear, frame(pose)), isNull);
      }
    });

    test('null for a mean-sided angle (developer, 4 Dec)', () {
      final mean = reps(
        driver: {
          'type': 'jointAngle',
          'points': ['shoulder', 'elbow', 'wrist'],
          'side': 'mean',
        },
        direction: Direction.decreasing,
        top: 150,
        bottom: 100,
      );
      final pose = frame({
        Joint.leftShoulder: p(300, 200),
        Joint.rightShoulder: p(200, 200),
        Joint.leftElbow: p(350, 200),
        Joint.rightElbow: p(150, 200),
        Joint.leftWrist: p(350, 150),
        Joint.rightWrist: p(150, 150),
      });
      expect(mean.movement.driver.measure(pose, front), isNotNull);
      expect(targetGuide(mean, front, pose), isNull);
    });
  });

  group('targetGuide, no guide', () {
    test('null for a hold', () {
      final hold = ExerciseDefinition(
        id: 'hold',
        cameraView: CameraView.front,
        movement: HoldDefinition(
          driver: m(_wristOffset),
          comparison: Comparison.greaterThan,
          level: 1,
          status: ThresholdStatus.provisional,
          source: 'test',
        ),
      );
      expect(targetGuide(hold, front, frame(frontPose())), isNull);
    });

    test('null for segmentTilt and leftRightDifference drivers', () {
      final tilt = reps(
        driver: {
          'type': 'segmentTilt',
          'points': ['shoulder', 'wrist'],
          'side': 'left',
        },
        direction: Direction.decreasing,
        top: 150,
        bottom: 100,
      );
      final diff = reps(
        driver: {
          'type': 'leftRightDifference',
          'of': {
            'type': 'verticalOffset',
            'points': ['shoulder', 'wrist'],
          },
        },
        direction: Direction.increasing,
        top: 0.1,
        bottom: 0.3,
      );
      final pose = frame(frontPose());
      for (final e in [tilt, diff]) {
        expect(e.movement.driver.measure(pose, front), isNotNull);
        expect(targetGuide(e, front, pose), isNull);
      }
    });
  });
}
