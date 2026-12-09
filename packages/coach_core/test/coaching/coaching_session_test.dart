import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'swap.dart';

import 'shipped_exercises.dart';

Landmark p(double x, double y, [double z = 0]) =>
    Landmark(x: x, y: y, z: z, likelihood: 1);

/// Near-right side view with the knee bent to [kneeDeg] (hip straight above
/// the knee, ankle swung forward); the far (left) leg stays straight. With
/// [swapped], every left/right label is exchanged, as in an ML Kit swap:
/// positions and depths stay, names change.
PoseFrame sideFrame(int ms, double kneeDeg, {bool swapped = false}) {
  final r = (180 - kneeDeg) * math.pi / 180;
  final ankleX = 300 + 100 * math.sin(r);
  final ankleY = 400 + 100 * math.cos(r);
  // Right side 50 depth units closer than the left.
  final landmarks = {
    Joint.nose: p(330, 80),
    Joint.rightShoulder: p(300, 100, -50),
    Joint.rightHip: p(300, 300, -50),
    Joint.rightKnee: p(300, 400, -50),
    Joint.rightAnkle: p(ankleX, ankleY, -50),
    Joint.leftShoulder: p(305, 100, 50),
    Joint.leftHip: p(305, 300, 50),
    Joint.leftKnee: p(305, 400, 50),
    Joint.leftAnkle: p(305, 500, 50),
  };
  return PoseFrame(
    timestamp: Duration(milliseconds: ms),
    imageWidth: 480,
    imageHeight: 640,
    landmarks: {
      for (final MapEntry(:key, :value) in landmarks.entries)
        (swapped ? mirrorJoint(key) : key): value,
    },
  );
}

void main() {
  d34OnRecordedTake();

  late ExerciseTable table;
  setUpAll(() async => table = await loadShipped());

  test('a side view needs the near side from setup', () {
    expect(
      () => CoachingSession(exercise: table.exercises['split_squat']!),
      throwsArgumentError,
    );
  });

  test('a frame result carries the smoothed frame only when measurable', () {
    final session = CoachingSession(
      exercise: table.exercises['split_squat']!,
      nearSide: Side.right,
    );
    final ok = session.addFrame(sideFrame(0, 170));
    expect(ok.plausible, isTrue);
    expect(ok.smoothed, isNotNull);
    expect(ok.smoothed!.timestamp, Duration.zero);
    final swapped = session.addFrame(sideFrame(40, 170, swapped: true));
    expect(swapped.plausible, isFalse);
    expect(swapped.smoothed, isNull);
    final empty = session.addFrame(
      PoseFrame(
        timestamp: const Duration(milliseconds: 80),
        imageWidth: 480,
        imageHeight: 640,
        landmarks: const {},
      ),
    );
    expect(empty.smoothed, isNull);
  });

  test('the smoother must use the session likelihood cutoff', () {
    expect(
      () => CoachingSession(
        exercise: table.exercises['wall_slide']!,
        smoother: LandmarkSmoother(minLikelihood: 0.9),
      ),
      throwsArgumentError,
    );
  });

  test('counts a synthetic split squat', () {
    final s = CoachingSession(
      exercise: table.exercises['split_squat']!,
      nearSide: Side.right,
      smoother: LandmarkSmoother(timeConstant: Duration.zero),
    );
    var t = 0;
    for (final deg in <double>[170, 150, 120, 95, 80, 95, 120, 150, 170]) {
      s.addFrame(sideFrame(t += 40, deg));
    }
    expect(s.repCount, 1);
    expect(s.reps.single.number, 1);
  });

  test('implausible frames are not measurable and skip the smoother', () {
    final s = CoachingSession(
      exercise: table.exercises['split_squat']!,
      nearSide: Side.right,
    );
    s.addFrame(sideFrame(0, 170));
    final r = s.addFrame(sideFrame(40, 80, swapped: true));
    expect(r.plausible, isFalse);
    expect(r.driver, isNull);
    expect(r.phase, MovementPhase.top);
    // The swapped frame never reached the smoother, so the next frame
    // smooths from the 170 degree pose only.
    final next = s.addFrame(sideFrame(80, 170));
    expect(next.driver, closeTo(170, 1e-6));
  });

  test('a frame with no pose is not measurable', () {
    final s = CoachingSession(exercise: table.exercises['wall_slide']!);
    final r = s.addFrame(
      PoseFrame(
        timestamp: Duration.zero,
        imageWidth: 480,
        imageHeight: 640,
        landmarks: {},
      ),
    );
    expect(r.plausible, isFalse);
    expect(r.driver, isNull);
    expect(r.phase, MovementPhase.waiting);
  });

  // FC-6: rep counts match the script on every recorded fixture.
  group('FC-6 on recorded fixtures', () {
    // Near side per take.
    // - split_squat_side_v2 (17 Nov 2026) is the supported setup (D15): left
    //   side to the camera with the left foot forward, so the near knee is
    //   the front knee. The rep levels are derived from it.
    // - split_squat_side_v1 (26 Oct 2026) was scripted "left side to the
    //   camera", but depth, facing direction and foot order all say right
    //   side to the camera with the left foot forward (see
    //   plausibility_test.dart), so the near knee is the BACK knee. That
    //   setup is retired (D15). The takes are kept, run with the side the
    //   data shows, as a second check that the levels are not tuned to one
    //   recording; they are not evidence about the supported setup.
    const nearSides = {
      'split_squat_side_v1': Side.right,
      'split_squat_side_v2': Side.left,
      'squat_side_v1': Side.left,
    };

    final files =
        Directory('test/fixtures/recorded')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    for (final file in files) {
      final name = file.uri.pathSegments.last;
      final fixture = PoseFixture.decode(file.readAsStringSync());
      final script = fixture.labels.script;
      final isRearSplitSquat =
          script.id == 'split_squat_side_v1' &&
          fixture.header.camera == FixtureCamera.rear;
      // The 26 Oct 2026 wall slide take started with the hands at shoulder
      // height (driver about 0 to 0.5 shoulder widths), not the script's
      // start position (upper arms at shoulder height, forearms up the wall,
      // driver about 0.6 to 1.7). The 28 Nov 2026 levels (top 1.05, bottom
      // 1.35) come from takes in the script's position and count none of its
      // reps; it is kept as a record of the other start, not forced to 11.
      final isOldStartWallSlide =
          name == 'wall_slide_front_v1_front_developer_20261026T094037Z.json';
      // The 28 Nov 2026 split squat levels (top 129, bottom 125) come from
      // takes where the developer stood at 133.7 degrees or more between
      // reps, so partial-depth reps (to 118.9) still count. On 17 Nov take 1
      // the developer stood at about 127.5 to 132 degrees between reps,
      // around the new top level, so reps merge. The 26 Oct take (back knee
      // nearest the camera, retired setup, D15) has the far foot forward, so
      // the leg-swap repair (M14), which expects the near foot in front,
      // relabels the legs in 492 of its 515 frames and it counts 9 (10
      // before the repair; docs/evaluation/o3-split-squat.md, Rep counting;
      // docs/evaluation/o3-split-squat-swap-repair.md). 17 Nov take 2
      // counted 12 with the levels alone (a bounce after rep 1, 9.1 degrees
      // down); with the 29 Nov minimum excursion of 30 degrees it counts 11.
      const oldSplitSquatCounts = {
        'split_squat_side_v1_front_developer_20261026T094146Z.json': (
          9,
          'far foot forward (retired setup), legs relabelled by the '
              'leg-swap repair',
        ),
        'split_squat_side_v2_front_developer_20261117T073602Z.json': (
          10,
          'stood about 127.5 to 132 degrees between reps, around the '
              '28 Nov top level of 129',
        ),
      };
      // Known miscounts, kept as found, not tuned away: asserted at their
      // actual count so any change is noticed. 28 Nov take 6 (held out,
      // mild): with the leg-swap repair (M14) it counts 11, 10 real dips (two
      // scripted reps merged) plus one walk-to-phone frame, so it matches the
      // script's 11 by coincidence and stays a miscount (9 before the
      // repair). See docs/evaluation/o3-split-squat-swap-repair.md and
      // docs/evaluation/o3-split-squat.md, Rep counting and Phantom reps.
      // Squat held-out take 6 (9 Dec 2026, mild) counts 13: its 11 scripted
      // reps (2.1 to 18.8 s) and two while the developer walked to the phone
      // (20.7 and 21.0 s, one at an impossible 3 degree knee angle). Held-out
      // takes are not trimmed after the run (docs/evaluation/o3-squat.md).
      const knownMiscounts = {
        'split_squat_side_v2_front_developer_20261128T095253Z.json': (
          11,
          'held-out take 6 counts 11: 10 real dips plus the walk to the '
              'phone, matching the script by coincidence (asserted below, '
              'docs/evaluation/o3-split-squat-swap-repair.md)',
          'docs/evaluation/o3-split-squat.md',
        ),
        'squat_side_v1_front_developer_20261209T073526Z.json': (
          13,
          'held-out take 6 counts 13: 11 scripted reps plus two on the walk '
              'to the phone (asserted below)',
          'docs/evaluation/o3-squat.md',
        ),
      };
      final oldSplitSquatCount = oldSplitSquatCounts[name];

      int count() {
        final s = CoachingSession(
          exercise: table.exercises[fixture.header.exercise]!,
          nearSide: nearSides[script.id],
        );
        fixture.frames.forEach(s.addFrame);
        return s.repCount;
      }

      test(
        '$name counts ${script.expectedRepCount} reps',
        () => expect(count(), script.expectedRepCount),
        // Known failure, not tuned away. This rear-camera take loses the
        // pose in 46 frames and fails the depth plausibility check (or
        // misses a shoulder or hip) in 28 more, and its landmarks drift while
        // standing (docs/spikes/increment-1-pose-spike.md, fixture
        // follow-up), so reps are missed: 5 of 11 are counted with the
        // 28 Nov 2026 levels, minimum excursion and the leg-swap repair
        // (M14; it has the far foot forward, so the repair relabels most of
        // its legs); 8 of 11 before the repair, 9 of 11 with the 17 Nov
        // levels, 8 of 11 with the earlier 118/108. The rear camera is not
        // used in v1 (D14).
        skip: isRearSplitSquat
            ? 'rear take: pose lost or implausible at top, far foot forward '
                  '(counts 5 of 11)'
            : isOldStartWallSlide
            ? 'other start position (hands at shoulder height): counts 0 of '
                  '11 with the 28 Nov levels'
            : oldSplitSquatCount != null
            ? '${oldSplitSquatCount.$2}: counts ${oldSplitSquatCount.$1} of 11'
            : knownMiscounts[name]?.$2 ?? false,
      );

      if (knownMiscounts[name] case (final actual, _, final report)?) {
        test('$name counts $actual reps, a known miscount ($report)', () {
          expect(count(), actual);
        });
      } else {
        test('$name never counts more reps than the script', () {
          expect(count(), lessThanOrEqualTo(script.expectedRepCount));
        });
      }
    }
  });
}

/// D34 on a real take: the shipped wall slide data, unchanged, on 28 Nov
/// 2026 take 1 (tuning). The script is 5 good reps, 3 with one elbow lower,
/// then 3 at half range with level elbows; the shipped uneven-elbow rule
/// flags reps 7, 8 and 9 (recorded_wall_slide_28nov_test.dart). The 26 Oct
/// take this test used before was recorded in another start position and
/// counts 0 reps with the 28 Nov levels.
void d34OnRecordedTake() {
  test('D34 on the recorded wall slide: correction, repeats, confirmation '
      'at rep ends only', () {
    final json =
        jsonDecode(File('$assetDir/wall_slide.json').readAsStringSync())
            as Map<String, Object?>;
    final rule = (json['rules']! as List).cast<Map<String, Object?>>().first;
    expect(rule['id'], 'uneven_elbow_height');
    final exercise = ExerciseDefinition.fromJson(json);
    final fixture = PoseFixture.decode(
      File(
        'test/fixtures/recorded/'
        'wall_slide_front_v1_front_developer_20261128T085543Z.json',
      ).readAsStringSync(),
    );
    final session = CoachingSession(exercise: exercise);
    final spoken = <(int, CueKind, String)>[];
    for (final f in fixture.frames) {
      final r = session.addFrame(f);
      if (r.cue case final c?) {
        // Only ever on the frame that completes a rep.
        expect(
          r.completedRep,
          isNotNull,
          reason: 'cue mid-rep at ${f.timestamp}',
        );
        spoken.add((r.repCount, c.kind, c.text));
      }
    }
    expect(session.repCount, 11);
    // Scripted uneven rep 6 is not flagged on this take, and rep 9 (the
    // first half-range rep) is, "from the change between segments"
    // (docs/evaluation/o3-wall-slide.md).
    expect(spoken, [
      (7, CueKind.correction, 'Wait, one elbow is lower. Keep them level.'),
      (8, CueKind.repeat, 'Wait. Keep your elbows level.'),
      (9, CueKind.repeat, 'Wait. Keep your elbows level.'),
      (10, CueKind.confirm, "That's it."),
    ]);
  });
}
