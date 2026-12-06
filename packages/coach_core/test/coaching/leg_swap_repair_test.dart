import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import 'shipped_exercises.dart';

const _recorded = 'test/fixtures/recorded';

/// A side-view split stance, built. The person faces right in the image
/// when [facingRight] (toes to the right of the heels), else left. The left
/// leg's joints sit at [leftX], the right leg's at [rightX] (ankle x; the
/// heel is 15 px behind and the toe 25 px ahead along the facing
/// direction). Upper body and face are fixed so tests can check they are
/// untouched.
PoseFrame _stance({
  required double leftX,
  required double rightX,
  bool facingRight = true,
  Set<Joint> missing = const {},
  double lowLikelihood = 0.99,
  Set<Joint> low = const {},
}) {
  final dir = facingRight ? 1.0 : -1.0;
  Landmark at(double x, double y, [double z = 0]) =>
      Landmark(x: x, y: y, z: z, likelihood: 0.99);
  final m = <Joint, Landmark>{
    Joint.nose: at(200 + 30 * dir, 80),
    Joint.leftEar: at(195, 75, -5),
    Joint.rightEar: at(205, 75, 5),
    Joint.leftShoulder: at(200, 150, -10),
    Joint.rightShoulder: at(205, 152, 10),
    Joint.leftElbow: at(210, 220, -10),
    Joint.rightElbow: at(215, 222, 10),
    Joint.leftWrist: at(220, 280, -10),
    Joint.rightWrist: at(225, 282, 10),
    Joint.leftHip: at(200, 300, -8),
    Joint.rightHip: at(204, 302, 8),
    Joint.leftKnee: at((200 + leftX) / 2, 380, -6),
    Joint.rightKnee: at((204 + rightX) / 2, 382, 6),
    Joint.leftAnkle: at(leftX, 460, -4),
    Joint.rightAnkle: at(rightX, 462, 4),
    Joint.leftHeel: at(leftX - 15 * dir, 470, -4),
    Joint.rightHeel: at(rightX - 15 * dir, 472, 4),
    Joint.leftFootIndex: at(leftX + 25 * dir, 475, -4),
    Joint.rightFootIndex: at(rightX + 25 * dir, 477, 4),
  };
  for (final j in low) {
    final l = m[j]!;
    m[j] = Landmark(x: l.x, y: l.y, z: l.z, likelihood: lowLikelihood);
  }
  m.removeWhere((j, _) => missing.contains(j));
  return PoseFrame(
    timestamp: const Duration(milliseconds: 40),
    imageWidth: 480,
    imageHeight: 640,
    landmarks: m,
  );
}

const _legs = [
  (Joint.leftHip, Joint.rightHip),
  (Joint.leftKnee, Joint.rightKnee),
  (Joint.leftAnkle, Joint.rightAnkle),
  (Joint.leftHeel, Joint.rightHeel),
  (Joint.leftFootIndex, Joint.rightFootIndex),
];

final _legJoints = {
  for (final (l, r) in _legs) ...[l, r],
};

/// Whether [out] is [frame] with every leg joint swapped left for right and
/// everything else the same.
void _expectSwapped(PoseFrame out, PoseFrame frame) {
  expect(out, isNot(same(frame)));
  for (final (l, r) in _legs) {
    expect(out.landmarks[l], frame.landmarks[r], reason: l.name);
    expect(out.landmarks[r], frame.landmarks[l], reason: r.name);
  }
  for (final j in frame.landmarks.keys) {
    if (_legJoints.contains(j)) continue;
    expect(out.landmarks[j], same(frame.landmarks[j]), reason: j.name);
  }
  expect(out.landmarks, hasLength(frame.landmarks.length));
  expect(out.timestamp, frame.timestamp);
  expect(out.imageWidth, frame.imageWidth);
  expect(out.imageHeight, frame.imageHeight);
}

PoseFrame _repair(
  PoseFrame f, {
  Side nearSide = Side.left,
  SideSelector leadingFoot = SideSelector.near,
}) => repairLegSwap(f, nearSide: nearSide, leadingFoot: leadingFoot);

void main() {
  group('repairLegSwap (M14 stance rule)', () {
    // Facing right: "ahead" is larger x. Left leg leads (near left, leading
    // near), so the left ankle should have the larger x.
    test('facing right, leading ankle ahead: unchanged', () {
      final f = _stance(leftX: 300, rightX: 120);
      expect(_repair(f), same(f));
    });

    test('facing right, leading ankle behind: legs swapped back', () {
      final f = _stance(leftX: 120, rightX: 300);
      _expectSwapped(_repair(f), f);
    });

    test('facing left, leading ankle ahead: unchanged', () {
      final f = _stance(leftX: 120, rightX: 300, facingRight: false);
      expect(_repair(f), same(f));
    });

    test('facing left, leading ankle behind: legs swapped back', () {
      final f = _stance(leftX: 300, rightX: 120, facingRight: false);
      _expectSwapped(_repair(f), f);
    });

    test('near side right, leading near: the right ankle must lead', () {
      final ok = _stance(leftX: 120, rightX: 300);
      final swapped = _stance(leftX: 300, rightX: 120);
      expect(_repair(ok, nearSide: Side.right), same(ok));
      _expectSwapped(_repair(swapped, nearSide: Side.right), swapped);
    });

    test('leading foot far: the far ankle must lead', () {
      // Near left, leading far: the right ankle leads.
      final ok = _stance(leftX: 120, rightX: 300);
      final swapped = _stance(leftX: 300, rightX: 120);
      expect(_repair(ok, leadingFoot: SideSelector.far), same(ok));
      _expectSwapped(_repair(swapped, leadingFoot: SideSelector.far), swapped);
      // Near right, leading far: the left ankle leads.
      expect(
        _repair(swapped, nearSide: Side.right, leadingFoot: SideSelector.far),
        same(swapped),
      );
      _expectSwapped(
        _repair(ok, nearSide: Side.right, leadingFoot: SideSelector.far),
        ok,
      );
    });

    test('hips are swapped with the legs; upper body and face untouched', () {
      final f = _stance(leftX: 120, rightX: 300);
      final out = _repair(f);
      expect(out.landmarks[Joint.leftHip], f.landmarks[Joint.rightHip]);
      expect(out.landmarks[Joint.rightHip], f.landmarks[Joint.leftHip]);
      for (final j in [
        Joint.nose,
        Joint.leftEar,
        Joint.rightEar,
        Joint.leftShoulder,
        Joint.rightShoulder,
        Joint.leftElbow,
        Joint.rightElbow,
        Joint.leftWrist,
        Joint.rightWrist,
      ]) {
        expect(out.landmarks[j], same(f.landmarks[j]), reason: j.name);
      }
    });

    test('a repaired frame is not swapped again', () {
      final f = _stance(leftX: 120, rightX: 300);
      final once = _repair(f);
      expect(_repair(once), same(once));
    });

    test('the facing sum does not change when the legs are swapped', () {
      final f = _stance(leftX: 120, rightX: 300);
      double facing(PoseFrame x) =>
          x.landmarks[Joint.leftFootIndex]!.x -
          x.landmarks[Joint.leftHeel]!.x +
          x.landmarks[Joint.rightFootIndex]!.x -
          x.landmarks[Joint.rightHeel]!.x;
      expect(facing(swapLegs(f)), facing(f));
    });

    test('one foot measurable: its own toe-heel direction decides', () {
      final f = _stance(leftX: 120, rightX: 300, missing: {Joint.rightHeel});
      _expectSwapped(_repair(f), f);
    });

    for (final j in [Joint.leftAnkle, Joint.rightAnkle]) {
      test('${j.name} missing: unchanged', () {
        final f = _stance(leftX: 120, rightX: 300, missing: {j});
        expect(_repair(f), same(f));
      });

      test('${j.name} below the likelihood cutoff: unchanged', () {
        final f = _stance(
          leftX: 120,
          rightX: 300,
          low: {j},
          lowLikelihood: 0.1,
        );
        expect(_repair(f), same(f));
      });
    }

    test('both feet missing a toe or heel: no facing, unchanged', () {
      for (final missing in [
        {Joint.leftFootIndex, Joint.rightFootIndex},
        {Joint.leftHeel, Joint.rightHeel},
        {Joint.leftFootIndex, Joint.rightHeel},
      ]) {
        final f = _stance(leftX: 120, rightX: 300, missing: missing);
        expect(_repair(f), same(f), reason: '$missing');
      }
    });

    test('facing sum 0: unchanged', () {
      // Left foot points right (+25 + 15 = 40), right foot left (-40).
      final base = _stance(leftX: 120, rightX: 300);
      final m = Map.of(base.landmarks);
      m[Joint.rightHeel] = Landmark(x: 300 + 15, y: 472, likelihood: 0.99);
      m[Joint.rightFootIndex] = Landmark(x: 300 - 25, y: 477, likelihood: 0.99);
      final f = PoseFrame(
        timestamp: base.timestamp,
        imageWidth: base.imageWidth,
        imageHeight: base.imageHeight,
        landmarks: m,
      );
      expect(_repair(f), same(f));
    });

    test('ankles at the same x: unchanged', () {
      final f = _stance(leftX: 200, rightX: 200);
      expect(_repair(f), same(f));
    });

    test('a frame with no landmarks: unchanged', () {
      final f = PoseFrame(
        timestamp: Duration.zero,
        imageWidth: 480,
        imageHeight: 640,
        landmarks: const {},
      );
      expect(_repair(f), same(f));
    });

    test('rejects a leading foot that is not near or far', () {
      expect(
        () => _repair(
          _stance(leftX: 120, rightX: 300),
          leadingFoot: SideSelector.left,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CoachingSession with the repair (M14)', () {
    late ExerciseDefinition wallSlide;
    late ExerciseDefinition splitSquat;
    setUpAll(() async {
      final t = await loadShipped();
      wallSlide = t.exercises['wall_slide']!;
      splitSquat = t.exercises['split_squat']!;
    });

    PoseFixture load(String name) =>
        PoseFixture.decode(File('$_recorded/$name').readAsStringSync());

    test('an exercise without a leading foot is unchanged frame for frame '
        '(wall slide, 28 Nov take 1)', () {
      expect(wallSlide.setup.leadingFoot, isNull);
      final fx = load(
        'wall_slide_front_v1_front_developer_20261128T085543Z.json',
      );
      final s = CoachingSession(exercise: wallSlide);
      for (final f in fx.frames) {
        expect(s.repair(f), same(f));
        s.addFrame(f);
      }
      expect(s.repCount, 11);
    });

    test('split squat take 5 has swaps repaired: rep 5 bottoms at about '
        '80.6 degrees (75.0 as recorded)', () {
      const take5 = 'split_squat_side_v2_front_developer_20261128T095831Z.json';
      final fx = load(take5);
      final s = CoachingSession(exercise: splitSquat, nearSide: Side.left);
      final repaired = fx.frames.where((f) => !identical(s.repair(f), f));
      expect(repaired, isNotEmpty);

      final rule = splitSquat.rules.singleWhere((r) => r.id == 'partial_depth');
      double rep5(ExerciseDefinition e) => ruleStatistics(
        exercise: e,
        rule: rule,
        fixture: fx,
        nearSide: Side.left,
      )[4]!;
      expect(rep5(splitSquat), closeTo(80.6, 0.05));
      expect(rep5(unrepairedSplitSquat()), closeTo(75.0, 0.05));
    });
  });
}
