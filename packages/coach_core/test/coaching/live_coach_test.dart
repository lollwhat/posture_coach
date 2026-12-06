import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'coaching_session_test.dart' show sideFrame;
import 'shipped_exercises.dart';

/// [f] with every landmark's y flipped in the image: the head ends up below
/// the hips, as from a phone held upside down. No upside-down take is
/// committed (the 28 Nov ones were rejected), so the upside-down tests build
/// their frames this way from upright frames.
PoseFrame flipY(PoseFrame f) => PoseFrame(
  timestamp: f.timestamp,
  imageWidth: f.imageWidth,
  imageHeight: f.imageHeight,
  landmarks: {
    for (final MapEntry(:key, :value) in f.landmarks.entries)
      key: Landmark(
        x: value.x,
        y: f.imageHeight - value.y,
        z: value.z,
        likelihood: value.likelihood,
      ),
  },
);

void main() {
  late ExerciseDefinition splitSquat;
  late ExerciseDefinition wallSlide;
  setUpAll(() async {
    final table = await loadShipped();
    splitSquat = table.exercises['split_squat']!;
    wallSlide = table.exercises['wall_slide']!;
  });

  const settings = LiveCoachSettings(
    readyAfter: Duration(milliseconds: 200),
    pauseAfter: Duration(milliseconds: 400),
    upsideDownWindow: Duration(milliseconds: 200),
  );
  LiveCoach coach() =>
      LiveCoach(exercise: splitSquat, nearSide: Side.right, settings: settings);

  /// Feeds [frame] (built for time `ms`) and returns the update.
  CoachUpdate feed(LiveCoach c, int ms, PoseFrame? Function(int ms) frame) =>
      c.addFrame(Duration(milliseconds: ms), frame(ms));

  PoseFrame standing(int ms) => sideFrame(ms, 170);
  PoseFrame upsideDownStanding(int ms) => flipY(standing(ms));
  PoseFrame? noPose(int ms) => null;

  /// Brings [c] into the coaching stage; returns the time of the last frame.
  int start(LiveCoach c) {
    for (var t = 0; t <= 200; t += 40) {
      feed(c, t, standing);
    }
    expect(c.stage, CoachStage.coaching);
    return 200;
  }

  /// One rep, 40 ms per frame, starting after [t]; returns the last time.
  int rep(LiveCoach c, int t) {
    for (final deg in <double>[150, 120, 95, 80, 80, 80, 95, 120, 150, 170]) {
      feed(c, t += 40, (ms) => sideFrame(ms, deg));
    }
    return t;
  }

  group('required joints (PP-2)', () {
    test('split squat needs the near leg, and both shoulders and hips', () {
      final c = MeasureContext(view: CameraView.side, nearSide: Side.left);
      expect(splitSquat.requiredJoints(c), {
        Joint.leftHip,
        Joint.leftKnee,
        Joint.leftAnkle,
        Joint.leftShoulder,
        Joint.rightShoulder,
        Joint.rightHip,
      });
    });

    test('wall slide needs shoulders, elbows and wrists on both sides', () {
      final c = MeasureContext(view: CameraView.front);
      expect(wallSlide.requiredJoints(c), {
        Joint.leftShoulder,
        Joint.rightShoulder,
        Joint.leftElbow,
        Joint.rightElbow,
        Joint.leftWrist,
        Joint.rightWrist,
      });
    });
  });

  group('FramingCheck', () {
    final context = MeasureContext(view: CameraView.side, nearSide: Side.right);
    FramingCheck check(PoseFrame? f) =>
        FramingCheck.of(f, exercise: splitSquat, context: context);

    test('no pose: every required joint is missing', () {
      final c = check(null);
      expect(c.ok, isFalse);
      expect(c.missing, splitSquat.requiredJoints(context));
    });

    test('a low-likelihood required joint is missing', () {
      final f = standing(0);
      final low = PoseFrame(
        timestamp: f.timestamp,
        imageWidth: f.imageWidth,
        imageHeight: f.imageHeight,
        landmarks: {
          ...f.landmarks,
          Joint.rightAnkle: Landmark(x: 1, y: 1, likelihood: 0.2),
        },
      );
      expect(check(low).missing, {Joint.rightAnkle});
      expect(check(low).wrongSide, isFalse);
    });

    test('the other side nearest the camera is the wrong side', () {
      expect(check(standing(0)).ok, isTrue);
      final c = check(sideFrame(0, 170, swapped: true));
      expect(c.missing, isEmpty);
      expect(c.wrongSide, isTrue);
      expect(c.ok, isFalse);
    });
  });

  group('LiveCoach', () {
    test('starts only after the framing has been good for readyAfter '
        '(PP-2)', () {
      final c = coach();
      expect(feed(c, 0, standing).stage, CoachStage.framing);
      expect(feed(c, 160, standing).stage, CoachStage.framing);
      final u = feed(c, 200, standing);
      expect(u.stage, CoachStage.coaching);
      expect(u.event, CoachEvent.started);
      // The frame that starts coaching is not itself counted.
      expect(u.result, isNull);
    });

    test('a bad frame restarts the wait', () {
      final c = coach();
      feed(c, 0, standing);
      feed(c, 160, noPose);
      expect(feed(c, 200, standing).stage, CoachStage.framing);
      expect(feed(c, 360, standing).stage, CoachStage.framing);
      expect(feed(c, 400, standing).event, CoachEvent.started);
    });

    test('never starts while a required joint is missing or the wrong side '
        'faces the camera', () {
      final c = coach();
      for (var t = 0; t < 2000; t += 40) {
        final u = feed(c, t, (ms) => sideFrame(ms, 170, swapped: true));
        expect(u.stage, CoachStage.framing);
        expect(u.framing.wrongSide, isTrue);
      }
    });

    test('movement during framing counts nothing', () {
      final c = coach();
      // Less than readyAfter of good frames at a time is impossible here
      // (the frames are all good), so use a coach that never gets ready.
      final slow = LiveCoach(
        exercise: splitSquat,
        nearSide: Side.right,
        settings: const LiveCoachSettings(readyAfter: Duration(hours: 1)),
      );
      rep(slow, 0);
      expect(slow.stage, CoachStage.framing);
      expect(slow.session.repCount, 0);
      expect(c.session.repCount, 0);
    });

    test('counts reps while coaching (FC-6)', () {
      final c = coach();
      var t = start(c);
      t = rep(c, t);
      t = rep(c, t);
      expect(c.session.repCount, 2);
      expect(c.summary().repCount, 2);
    });

    test('a short gap does not pause (PP-5)', () {
      final c = coach();
      var t = start(c);
      for (var i = 0; i < 9; i++) {
        expect(feed(c, t += 40, noPose).stage, CoachStage.coaching);
      }
      expect(feed(c, t += 40, standing).event, isNull);
      // The bad run was broken, so another short gap still does not pause.
      for (var i = 0; i < 9; i++) {
        expect(feed(c, t += 40, noPose).stage, CoachStage.coaching);
      }
    });

    test('leaving the frame for pauseAfter pauses; no reps or cues are '
        'counted until back in frame for readyAfter (PP-5)', () {
      final c = coach();
      var t = start(c);
      t = rep(c, t);
      CoachUpdate? u;
      for (var i = 0; i <= 10; i++) {
        u = feed(c, t += 40, noPose);
      }
      expect(u!.stage, CoachStage.paused);
      expect(u.event, CoachEvent.paused);

      // While paused, frames do not reach the rep engine.
      final wrongWay = feed(
        c,
        t += 40,
        (ms) => sideFrame(ms, 80, swapped: true),
      );
      expect(wrongWay.stage, CoachStage.paused);
      expect(wrongWay.result, isNull);

      // Back in frame: resumes after readyAfter, keeping the earlier rep.
      for (var i = 0; i < 5; i++) {
        expect(feed(c, t += 40, standing).stage, CoachStage.paused);
      }
      u = feed(c, t += 40, standing);
      expect(u.stage, CoachStage.coaching);
      expect(u.event, CoachEvent.resumed);
      expect(c.session.repCount, 1);
      rep(c, t);
      expect(c.session.repCount, 2);
    });

    test('an interruption pauses at once and keeps the reps (NF-13)', () {
      final c = coach();
      expect(c.interrupt(), isFalse);
      expect(c.stage, CoachStage.framing);
      var t = start(c);
      t = rep(c, t);
      expect(c.interrupt(), isTrue);
      expect(c.stage, CoachStage.paused);
      expect(feed(c, t += 5000, standing).stage, CoachStage.paused);
      for (var i = 0; i < 4; i++) {
        feed(c, t += 40, standing);
      }
      expect(feed(c, t += 40, standing).event, CoachEvent.resumed);
      expect(c.session.repCount, 1);
    });

    test('a rep in progress when the pause began is dropped: standing up '
        'after the pause completes nothing', () {
      final c = coach();
      var t = start(c);
      // Lower to the bottom, then leave the frame.
      for (final deg in <double>[150, 120, 95, 80]) {
        feed(c, t += 40, (ms) => sideFrame(ms, deg));
      }
      expect(c.session.phase, MovementPhase.bottom);
      for (var i = 0; i <= 10; i++) {
        feed(c, t += 40, noPose);
      }
      expect(c.stage, CoachStage.paused);
      expect(c.session.phase, MovementPhase.waiting);
      // Back, standing: resumes, and the unseen rise is not a rep.
      for (var i = 0; i < 12; i++) {
        feed(c, t += 40, standing);
      }
      expect(c.stage, CoachStage.coaching);
      expect(c.session.repCount, 0);
      // The next full rep counts as usual.
      rep(c, t);
      expect(c.session.repCount, 1);
    });

    test('a hold does not gain the time spent paused or interrupted', () {
      final hold = ExerciseDefinition.fromJson({
        'id': 'demo_hold',
        'cameraView': 'side',
        'movement': {
          'type': 'hold',
          'driver': {
            'type': 'jointAngle',
            'points': ['hip', 'knee', 'ankle'],
            'side': 'near',
          },
          'inPositionWhen': 'lessThan',
          'level': 100,
          'status': 'provisional',
          'source': 'test',
        },
      });
      final c = LiveCoach(
        exercise: hold,
        nearSide: Side.right,
        settings: settings,
      );
      PoseFrame inPosition(int ms) => sideFrame(ms, 80);
      var t = 0;
      for (; t <= 200; t += 40) {
        feed(c, t, inPosition);
      }
      for (var i = 0; i < 25; i++) {
        feed(c, t += 40, inPosition);
      }
      final before = c.session.held;
      expect(before, greaterThan(const Duration(milliseconds: 900)));

      // Backgrounded for a minute while in position.
      expect(c.interrupt(), isTrue);
      t += 60000;
      for (var i = 0; i < 10; i++) {
        feed(c, t += 40, inPosition);
      }
      expect(c.stage, CoachStage.coaching);
      expect(c.session.held - before, lessThan(const Duration(seconds: 1)));

      // Wrong-side frames (still "in position" by angle) until it pauses.
      for (var i = 0; i <= 11; i++) {
        feed(c, t += 40, (ms) => sideFrame(ms, 80, swapped: true));
      }
      expect(c.stage, CoachStage.paused);
      final atPause = c.session.held;
      t += 30000;
      for (var i = 0; i < 10; i++) {
        feed(c, t += 40, inPosition);
      }
      expect(c.stage, CoachStage.coaching);
      expect(c.session.held - atPause, lessThan(const Duration(seconds: 1)));
    });

    test('a rep done while paused is not counted', () {
      final c = coach();
      var t = start(c);
      for (var i = 0; i <= 10; i++) {
        feed(c, t += 40, noPose);
      }
      expect(c.stage, CoachStage.paused);
      // Good frames, but each run is shorter than readyAfter.
      for (final deg in <double>[150, 120, 95, 80]) {
        feed(c, t += 40, (ms) => sideFrame(ms, deg));
      }
      feed(c, t += 40, noPose);
      for (final deg in <double>[95, 120, 150, 170]) {
        feed(c, t += 40, (ms) => sideFrame(ms, deg));
      }
      expect(c.stage, CoachStage.paused);
      expect(c.session.repCount, 0);
    });
  });

  group('upside-down phone (D43, known issue 28 Nov)', () {
    test('head below the hips keeps coaching in framing, though every '
        'required joint is in view', () {
      final c = coach();
      for (var t = 0; t <= 3000; t += 40) {
        final u = feed(c, t, upsideDownStanding);
        expect(u.stage, CoachStage.framing, reason: 'at $t ms');
        expect(u.event, isNull);
        expect(u.framing.missing, isEmpty);
        expect(u.framing.wrongSide, isFalse);
        expect(u.framing.upsideDown, isTrue);
        expect(u.framing.ok, isFalse);
      }
      expect(c.session.repCount, 0);
    });

    test('turning back upright lets coaching start once the window is '
        'upright and the framing has been good for readyAfter', () {
      final c = coach();
      var t = 0;
      for (; t <= 2000; t += 40) {
        feed(c, t, upsideDownStanding);
      }
      final upright = t;
      CoachUpdate u;
      do {
        u = feed(c, t += 40, standing);
      } while (u.event == null && t < upright + 2000);
      expect(u.event, CoachEvent.started);
      expect(u.framing.upsideDown, isFalse);
      // Not before the window turned upright plus readyAfter.
      expect(t - upright, greaterThanOrEqualTo(200));
      expect(t - upright, lessThanOrEqualTo(200 + 200 + 80));
    });

    test('turning upside down mid-set pauses at once, before pauseAfter, '
        'and keeps the reps so far', () {
      final c = coach();
      var t = rep(c, start(c));
      expect(c.session.repCount, 1);
      final flipped = t;
      CoachUpdate u;
      do {
        u = feed(c, t += 40, upsideDownStanding);
      } while (u.event == null && t < flipped + 2000);
      expect(u.event, CoachEvent.paused);
      expect(u.stage, CoachStage.paused);
      expect(u.result, isNull, reason: 'the pausing frame is not counted');
      expect(t - flipped, lessThan(settings.pauseAfter.inMilliseconds));

      // Reps done upside down are not counted.
      for (final deg in <double>[150, 120, 95, 80, 80, 95, 120, 150, 170]) {
        final v = feed(c, t += 40, (ms) => flipY(sideFrame(ms, deg)));
        expect(v.stage, CoachStage.paused);
        expect(v.result, isNull);
      }
      expect(c.session.repCount, 1);
    });

    test('an inverted frame reaches the rep engine only as not '
        'measurable, even before the window says upside down', () {
      final c = coach();
      var t = rep(c, start(c));
      final u = feed(c, t += 40, upsideDownStanding);
      expect(u.framing.upsideDown, isFalse, reason: 'one frame of six');
      expect(u.stage, CoachStage.coaching);
      expect(u.result, isNotNull);
      expect(u.result!.smoothed, isNull);
      expect(u.result!.completedRep, isNull);
    });

    test('frames where it cannot be told do not count either way', () {
      final c = coach();
      var t = start(c);
      // No pose for a short gap (under pauseAfter): still coaching, and the
      // empty frames do not outvote the upright ones.
      for (var i = 0; i < 5; i++) {
        final u = feed(c, t += 40, noPose);
        expect(u.framing.upsideDown, isFalse);
        expect(u.stage, CoachStage.coaching);
      }
    });
  });

  group('recorded split squat, front leg nearest the camera (D15)', () {
    final take = PoseFixture.decode(
      File(
        'test/fixtures/recorded/'
        'split_squat_side_v2_front_developer_20261117T073602Z.json',
      ).readAsStringSync(),
    );

    test('every frame passes the framing check with the left side near '
        '(after the leg-swap repair, as LiveCoach checks it)', () {
      final context = MeasureContext(
        view: CameraView.side,
        nearSide: Side.left,
      );
      final session = CoachingSession(
        exercise: splitSquat,
        nearSide: Side.left,
      );
      for (final f in take.frames) {
        final check = FramingCheck.of(
          session.repair(f),
          exercise: splitSquat,
          context: context,
        );
        expect(check.ok, isTrue, reason: 'at ${f.timestamp}');
      }
    });

    test('the framing check sees the repaired frame (M14): 28 Nov take 5 '
        'starts with a swap whose repair makes it implausible', () {
      final take5 = PoseFixture.decode(
        File(
          'test/fixtures/recorded/'
          'split_squat_side_v2_front_developer_20261128T095831Z.json',
        ).readAsStringSync(),
      );
      final first = take5.frames.first;
      final context = MeasureContext(
        view: CameraView.side,
        nearSide: Side.left,
      );
      // As detected, the first frame passes; repaired, it does not.
      expect(
        FramingCheck.of(first, exercise: splitSquat, context: context).ok,
        isTrue,
      );
      final c = LiveCoach(exercise: splitSquat, nearSide: Side.left);
      expect(c.session.repair(first), isNot(same(first)));
      final u = c.addFrame(first.timestamp, first);
      expect(u.framing.wrongSide, isTrue);
    });

    // The two counting runs use 28 Nov 2026 take 1 (tuning; about 23 s
    // standing before rep 1). The 17 Nov takes no longer count 11 with the
    // 28 Nov levels (docs/evaluation/o3-split-squat.md); the other 28 Nov
    // takes end with a pause when the developer walks to the phone.
    final countTake = PoseFixture.decode(
      File(
        'test/fixtures/recorded/'
        'split_squat_side_v2_front_developer_20261128T093940Z.json',
      ).readAsStringSync(),
    );

    test('a take with its own still start runs live as '
        'recorded: starts once, never pauses, counts every rep', () {
      final c = LiveCoach(exercise: splitSquat, nearSide: Side.left);
      final events = [
        for (final f in countTake.frames) ?c.addFrame(f.timestamp, f).event,
      ];
      expect(events, [CoachEvent.started]);
      expect(c.session.repCount, countTake.labels.script.expectedRepCount);
    });

    test('run live: starts once, never pauses, and counts every rep after '
        'a still start', () {
      final c = LiveCoach(exercise: splitSquat, nearSide: Side.left);
      final events = <CoachEvent>[];
      void add(Duration at, PoseFrame f) {
        final e = c.addFrame(at, f).event;
        if (e != null) events.add(e);
      }

      // An extra still lead-in on the first frame, as for a take that
      // starts moving within a second of "Go" (the 17 Nov takes did).
      const leadIn = Duration(milliseconds: 1500);
      for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40) {
        add(Duration(milliseconds: ms), countTake.frames.first);
      }
      for (final f in countTake.frames) {
        add(f.timestamp + leadIn, f);
      }
      expect(events, [CoachEvent.started]);
      expect(c.session.repCount, countTake.labels.script.expectedRepCount);
    });

    test('with the wrong side given, it never starts', () {
      final c = LiveCoach(exercise: splitSquat, nearSide: Side.right);
      for (final f in take.frames) {
        final u = c.addFrame(f.timestamp, f);
        expect(u.stage, CoachStage.framing);
      }
    });

    test('the take flipped upside down never starts and counts nothing', () {
      final c = LiveCoach(exercise: splitSquat, nearSide: Side.left);
      for (final f in countTake.frames) {
        final u = c.addFrame(f.timestamp, flipY(f));
        expect(u.stage, CoachStage.framing, reason: 'at ${f.timestamp}');
      }
      expect(c.session.repCount, 0);
    });

    test('the take turned upside down after rep 3 pauses and counts no '
        'more', () {
      final c = LiveCoach(exercise: splitSquat, nearSide: Side.left);
      final events = <CoachEvent>[];
      var flipped = false;
      var repsAtFlip = 0;
      for (final f in countTake.frames) {
        if (!flipped && c.session.repCount == 3) {
          flipped = true;
          repsAtFlip = c.session.repCount;
        }
        final e = c.addFrame(f.timestamp, flipped ? flipY(f) : f).event;
        if (e != null) events.add(e);
      }
      expect(flipped, isTrue);
      expect(events, [CoachEvent.started, CoachEvent.paused]);
      expect(c.session.repCount, repsAtFlip);
    });
  });

  group('ExerciseSummary (FC-7)', () {
    test('counts flagged reps per rule', () {
      final s = ExerciseSummary(
        exerciseId: 'split_squat',
        isHold: false,
        held: Duration.zero,
        reps: [
          RepResult(number: 1, completedAt: Duration.zero, flaggedRules: []),
          RepResult(
            number: 2,
            completedAt: Duration.zero,
            flaggedRules: ['a', 'b'],
          ),
          RepResult(number: 3, completedAt: Duration.zero, flaggedRules: ['a']),
        ],
      );
      expect(s.repCount, 3);
      expect(s.reps.where((r) => r.flagged), hasLength(2));
      expect(s.flaggedRepsByRule, {'a': 2, 'b': 1});
    });
  });
}
