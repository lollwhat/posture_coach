import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'coaching_session_test.dart' show sideFrame;
import 'shipped_exercises.dart';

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
  );
  LiveCoach coach() =>
      LiveCoach(exercise: splitSquat, nearSide: Side.right, settings: settings);

  /// Feeds [frame] (built for time `ms`) and returns the update.
  CoachUpdate feed(LiveCoach c, int ms, PoseFrame? Function(int ms) frame) =>
      c.addFrame(Duration(milliseconds: ms), frame(ms));

  PoseFrame standing(int ms) => sideFrame(ms, 170);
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
      expect(s.flaggedRepCount, 2);
      expect(s.flaggedRepsByRule, {'a': 2, 'b': 1});
    });
  });
}
