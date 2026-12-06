import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';

const _recorded = 'test/fixtures/recorded';

/// 28 Nov tuning take 1 of each exercise (D26). With the shipped
/// definitions, wall slide counts rep 1 from 1.07 s (leaves the top) to
/// 1.79 s (counted), flags reps 7 to 9 (uneven elbows) and counts 11;
/// split squat (left side near) counts rep 1 from 23.84 s to 24.97 s,
/// flags reps 9 to 11 (partial depth) and counts 11.
const _wallSlideTake =
    'wall_slide_front_v1_front_developer_20261128T085543Z.json';
const _splitSquatTake =
    'split_squat_side_v2_front_developer_20261128T093940Z.json';

PoseFixture _load(String name) =>
    PoseFixture.decode(File('$_recorded/$name').readAsStringSync());

/// About one frame at 24 fps.
const _frame = 0.045;

double _seconds(Duration d) => d.inMicroseconds / 1e6;

void main() {
  late ExerciseDefinition wallSlide;
  late ExerciseDefinition splitSquat;
  late PoseFixture wallSlideFixture;
  late PoseFixture splitSquatFixture;

  setUpAll(() async {
    final table = await loadShipped();
    wallSlide = table.exercises['wall_slide']!;
    splitSquat = table.exercises['split_squat']!;
    wallSlideFixture = _load(_wallSlideTake);
    splitSquatFixture = _load(_splitSquatTake);
  });

  DemonstrationClip wallSlideClip(int rep, {PoseFixture? fixture}) =>
      makeDemonstration(
        exercise: wallSlide,
        fixture: fixture ?? wallSlideFixture,
        sourceFixture: _wallSlideTake,
        rep: rep,
      );

  group('makeDemonstration on recorded takes', () {
    test('wall slide rep 1: header and the rep with 0.5 s either side', () {
      final clip = wallSlideClip(1);
      expect(clip.exercise, 'wall_slide');
      expect(clip.cameraView, CameraView.front);
      expect(clip.sourceFixture, _wallSlideTake);
      expect(clip.sourceRep, 1);
      expect(clip.imageWidth, wallSlideFixture.header.imageWidth);
      expect(clip.imageHeight, wallSlideFixture.header.imageHeight);
      expect(clip.minLikelihood, PoseFrame.defaultMinLikelihood);
      expect(clip.frames.first.time, Duration.zero);
      // 0.57 s to 2.29 s of the take.
      expect(_seconds(clip.duration), closeTo(1.79 - 1.07 + 1.0, _frame));
    });

    test('split squat rep 1 (left side near)', () {
      final clip = makeDemonstration(
        exercise: splitSquat,
        fixture: splitSquatFixture,
        sourceFixture: _splitSquatTake,
        rep: 1,
        nearSide: Side.left,
      );
      expect(clip.cameraView, CameraView.side);
      expect(_seconds(clip.duration), closeTo(24.97 - 23.84 + 1.0, _frame));
      expect(clip.frames.first.points, contains(Joint.leftKnee));
    });

    test('points are the session\'s smoothed landmarks, rounded to 0.1 px', () {
      final clip = wallSlideClip(1);
      final session = CoachingSession(exercise: wallSlide);
      final smoothed = <Duration, PoseFrame>{};
      Duration? leftTop;
      var previous = MovementPhase.waiting;
      for (final f in wallSlideFixture.frames) {
        final r = session.addFrame(f);
        if (r.smoothed case final s?) smoothed[f.timestamp] = s;
        if (leftTop == null &&
            previous == MovementPhase.top &&
            r.phase != MovementPhase.top) {
          leftTop = f.timestamp;
        }
        previous = r.phase;
      }
      // Clip time 0 is the first measured frame at most 0.5 s before rep 1
      // leaves the top. Rep 1 leaves the top once on this take, so the first
      // departure is also the last before it is counted.
      final origin = smoothed.keys.firstWhere(
        (t) => t >= leftTop! - demonstrationPadding,
      );
      var checked = 0;
      for (final f in clip.frames) {
        final source = smoothed[origin + f.time]!;
        for (final MapEntry(key: joint, value: p) in f.points.entries) {
          final l = source.landmark(joint)!;
          expect(p.x, closeTo(l.x, 0.05 + 1e-9));
          expect(p.y, closeTo(l.y, 0.05 + 1e-9));
          expect((p.x * 10).roundToDouble(), closeTo(p.x * 10, 1e-6));
          checked++;
        }
      }
      expect(checked, greaterThan(100));
    });

    test('leaves out landmarks below the painter\'s likelihood', () {
      // The same take with the left ear always weak.
      PoseFrame weakEar(PoseFrame f) => PoseFrame(
        timestamp: f.timestamp,
        imageWidth: f.imageWidth,
        imageHeight: f.imageHeight,
        landmarks: {
          ...f.landmarks,
          if (f.landmarks[Joint.leftEar] case final l?)
            Joint.leftEar: Landmark(x: l.x, y: l.y, likelihood: 0.49),
        },
      );
      final fixture = PoseFixture(
        header: wallSlideFixture.header,
        labels: wallSlideFixture.labels,
        frames: [for (final f in wallSlideFixture.frames) weakEar(f)],
      );
      final clip = wallSlideClip(1, fixture: fixture);
      expect(
        clip.frames.where((f) => f.points.containsKey(Joint.leftEar)),
        isEmpty,
      );
      expect(
        clip.frames.where((f) => f.points.containsKey(Joint.leftShoulder)),
        isNotEmpty,
      );
      // The unchanged take keeps the ear.
      expect(
        wallSlideClip(
          1,
        ).frames.where((f) => f.points.containsKey(Joint.leftEar)),
        isNotEmpty,
      );
    });

    test('refuses a flagged rep', () {
      expect(
        () => wallSlideClip(7),
        throwsA(
          isA<DemonstrationRefused>().having(
            (e) => e.message,
            'message',
            contains('uneven_elbow_height'),
          ),
        ),
      );
      expect(
        () => makeDemonstration(
          exercise: splitSquat,
          fixture: splitSquatFixture,
          sourceFixture: _splitSquatTake,
          rep: 9,
          nearSide: Side.left,
        ),
        throwsA(
          isA<DemonstrationRefused>().having(
            (e) => e.message,
            'message',
            contains('partial_depth'),
          ),
        ),
      );
    });

    test('refuses a rep the definition did not count', () {
      expect(
        () => wallSlideClip(12),
        throwsA(
          isA<DemonstrationRefused>().having(
            (e) => e.message,
            'message',
            contains('counted 11 reps'),
          ),
        ),
      );
    });
  });

  group('shipped clips (developer approval, M5)', () {
    // Each shipped clip is the cleanest rep (developer's definition, 4 Dec):
    // the top candidate over every committed tuning take of its exercise.
    // Regenerating it must give the committed file, so a stale or
    // hand-edited clip, a format change, or a change to the data or ranking
    // that picks another rep fails here.
    for (final (id, nearSide) in [
      ('wall_slide', null),
      ('split_squat', Side.left),
    ]) {
      test('$id is the cleanest rep of the tuning takes', () {
        final exercise = id == 'wall_slide' ? wallSlide : splitSquat;
        final takes =
            <String, PoseFixture>{
              for (final f in Directory(_recorded).listSync().whereType<File>())
                if (f.path.endsWith('.json'))
                  f.uri.pathSegments.last: PoseFixture.decode(
                    f.readAsStringSync(),
                  ),
            }..removeWhere(
              (_, fx) =>
                  fx.header.exercise != id ||
                  TakeSet.fromNotes(fx.header.notes) != TakeSet.tuning,
            );
        expect(takes, hasLength(3));
        final best = rankDemonstrationCandidates([
          for (final MapEntry(key: name, value: fx) in takes.entries)
            ...demonstrationCandidates(
              take: name,
              exercise: exercise,
              fixture: fx,
              nearSide: nearSide,
            ),
        ]).first;

        final shipped = DemonstrationClip.decode(
          File('../../assets/demos/$id.json').readAsStringSync(),
        );
        expect(shipped.sourceFixture, best.take);
        expect(shipped.sourceRep, best.rep);
        final made = makeDemonstration(
          exercise: exercise,
          fixture: takes[best.take]!,
          sourceFixture: best.take,
          rep: best.rep,
          nearSide: nearSide,
        );
        expect(shipped.toJson(), made.toJson());
      });
    }

    test('the approved reps (4 Dec, with the tracking check)', () {
      String source(String id) {
        final c = DemonstrationClip.decode(
          File('../../assets/demos/$id.json').readAsStringSync(),
        );
        return '${c.sourceFixture} rep ${c.sourceRep}';
      }

      expect(source('wall_slide'), '$_wallSlideTake rep 5');
      expect(source('split_squat'), '$_splitSquatTake rep 1');
    });
  });

  group('tracking check (developer choice, 4 Dec)', () {
    // 28 Nov split squat take 5 (tuning): rep 5 has no form cue but ML Kit
    // swaps the legs at its end; as recorded, the left foot index moves
    // 18.5 body sizes per second at 1.83 s into the clip. The leg-swap
    // repair (M14) removes that glitch, so these tests run the take without
    // it (unrepairedSplitSquat) to keep a real recorded jump as the failing
    // case (developer's choice, 7 Dec).
    const take5 = 'split_squat_side_v2_front_developer_20261128T095831Z.json';
    late ExerciseDefinition unrepaired;
    setUpAll(() => unrepaired = unrepairedSplitSquat());

    test('refuses a rep whose clip jumps faster than the limit', () {
      expect(
        () => makeDemonstration(
          exercise: unrepaired,
          fixture: _load(take5),
          sourceFixture: take5,
          rep: 5,
          nearSide: Side.left,
        ),
        throwsA(
          isA<DemonstrationRefused>().having(
            (e) => e.message,
            'message',
            allOf(contains('leftFootIndex'), contains('body sizes per second')),
          ),
        ),
      );
    });

    test('the same rep is made with a higher limit', () {
      final clip = makeDemonstration(
        exercise: unrepaired,
        fixture: _load(take5),
        sourceFixture: take5,
        rep: 5,
        nearSide: Side.left,
        maxSpeed: 20,
      );
      final move = fastestMove(
        clip,
        MeasureContext(view: CameraView.side, nearSide: Side.left),
      )!;
      expect(move.joint, Joint.leftFootIndex);
      expect(move.speed, closeTo(18.5, 0.05));
      expect(move.speed, greaterThan(demonstrationMaxSpeed));
    });

    test('with the leg-swap repair (M14) the same rep passes', () {
      final clip = makeDemonstration(
        exercise: splitSquat,
        fixture: _load(take5),
        sourceFixture: take5,
        rep: 5,
        nearSide: Side.left,
      );
      final move = fastestMove(
        clip,
        MeasureContext(view: CameraView.side, nearSide: Side.left),
      )!;
      expect(move.speed, closeTo(9.0, 0.05));
    });

    test('the shipped clips move no faster than the limit', () {
      for (final (id, context) in [
        ('wall_slide', MeasureContext(view: CameraView.front)),
        (
          'split_squat',
          MeasureContext(view: CameraView.side, nearSide: Side.left),
        ),
      ]) {
        final clip = DemonstrationClip.decode(
          File('../../assets/demos/$id.json').readAsStringSync(),
        );
        expect(
          fastestMove(clip, context)!.speed,
          lessThanOrEqualTo(demonstrationMaxSpeed),
          reason: id,
        );
      }
    });
  });

  group('fastestMove', () {
    // Front view, shoulders 100 px apart: body size 100 px.
    DemonstrationFrame frame(int ms, {double wristX = 300, double? shoulder}) =>
        DemonstrationFrame(
          time: Duration(milliseconds: ms),
          points: {
            Joint.leftShoulder: ImagePoint(shoulder ?? 250, 200),
            Joint.rightShoulder: const ImagePoint(150, 200),
            Joint.leftWrist: ImagePoint(wristX, 100),
          },
        );
    DemonstrationClip clip(List<DemonstrationFrame> frames) =>
        DemonstrationClip(
          exercise: 'wall_slide',
          cameraView: CameraView.front,
          imageWidth: 480,
          imageHeight: 640,
          sourceFixture: 'hand-made',
          sourceRep: 1,
          minLikelihood: 0.5,
          frames: frames,
        );
    final front = MeasureContext(view: CameraView.front);

    test('distance over body size over time, the fastest step', () {
      final move = fastestMove(
        clip([
          frame(0),
          frame(100, wristX: 330), // 30 px in 0.1 s: 3 body sizes/s
          frame(150, wristX: 355), // 25 px in 0.05 s: 5 body sizes/s
        ]),
        front,
      )!;
      expect(move.joint, Joint.leftWrist);
      expect(move.speed, closeTo(5, 1e-9));
      expect(move.at, const Duration(milliseconds: 150));
    });

    test('uses the later frame\'s body size', () {
      // Shoulders 200 px apart in the later frame: 40 px in 0.1 s is 2.
      final move = fastestMove(
        clip([frame(0), frame(100, wristX: 340, shoulder: 350)]),
        front,
      )!;
      expect(move.joint, Joint.leftShoulder);
      expect(move.speed, closeTo(100 / 200 / 0.1, 1e-9));
    });

    test('side view: body size is the near-side torso', () {
      // Near (left) torso 100 px, far (right) torso 50 px; the knee moves
      // 50 px in 0.1 s: 5 near-torso lengths per second (10 if the far side
      // were used).
      DemonstrationFrame side(int ms, double kneeX) => DemonstrationFrame(
        time: Duration(milliseconds: ms),
        points: {
          Joint.leftShoulder: const ImagePoint(200, 100),
          Joint.leftHip: const ImagePoint(200, 200),
          Joint.rightShoulder: const ImagePoint(210, 150),
          Joint.rightHip: const ImagePoint(210, 200),
          Joint.leftKnee: ImagePoint(kneeX, 300),
        },
      );
      final c = DemonstrationClip(
        exercise: 'split_squat',
        cameraView: CameraView.side,
        imageWidth: 480,
        imageHeight: 640,
        sourceFixture: 'hand-made',
        sourceRep: 1,
        minLikelihood: 0.5,
        frames: [side(0, 150), side(100, 200)],
      );
      final move = fastestMove(
        c,
        MeasureContext(view: CameraView.side, nearSide: Side.left),
      )!;
      expect(move.joint, Joint.leftKnee);
      expect(move.speed, closeTo(5, 1e-9));
    });

    test('a landmark missing in either frame is not compared', () {
      // The wrist is missing in the middle frame, so its 300 px jump from
      // the first to the last frame is never measured (a documented blind
      // spot); only the shoulders, which stay still, are compared.
      final missing = DemonstrationFrame(
        time: const Duration(milliseconds: 50),
        points: {
          Joint.leftShoulder: const ImagePoint(250, 200),
          Joint.rightShoulder: const ImagePoint(150, 200),
        },
      );
      final move = fastestMove(
        clip([frame(0), missing, frame(100, wristX: 600)]),
        front,
      )!;
      expect(move.speed, 0);
    });

    test('checkTracking: refuses above the limit and when unmeasurable', () {
      // 25 px in 0.125 s over 100 px: exactly 2 body sizes per second, so
      // a speed at the limit is allowed.
      final ok = clip([frame(0), frame(125, wristX: 325)]);
      expect(fastestMove(ok, front)!.speed, 2);
      checkTracking(ok, front);
      checkTracking(ok, front, maxSpeed: 2);
      expect(
        () => checkTracking(ok, front, maxSpeed: 1.99),
        throwsA(
          isA<DemonstrationRefused>().having(
            (e) => e.message,
            'message',
            allOf(contains('leftWrist'), contains('rep 1 on hand-made')),
          ),
        ),
      );
      expect(
        () => checkTracking(clip([frame(0)]), front),
        throwsA(
          isA<DemonstrationRefused>().having(
            (e) => e.message,
            'message',
            contains('could not be checked'),
          ),
        ),
      );
    });

    test('null with a single frame or no body size', () {
      expect(fastestMove(clip([frame(0)]), front), isNull);
      final noShoulder = DemonstrationFrame(
        time: const Duration(milliseconds: 100),
        points: {Joint.leftWrist: const ImagePoint(400, 100)},
      );
      expect(fastestMove(clip([frame(0), noShoulder]), front), isNull);
    });
  });

  group('makeDemonstration arguments', () {
    test('rejects a fixture of another exercise', () {
      expect(
        () => makeDemonstration(
          exercise: splitSquat,
          fixture: wallSlideFixture,
          sourceFixture: _wallSlideTake,
          rep: 1,
          nearSide: Side.left,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a missing near side on a side view', () {
      expect(
        () => makeDemonstration(
          exercise: splitSquat,
          fixture: splitSquatFixture,
          sourceFixture: _splitSquatTake,
          rep: 1,
        ),
        throwsArgumentError,
      );
    });

    test('rejects a near side on a front view', () {
      expect(
        () => makeDemonstration(
          exercise: wallSlide,
          fixture: wallSlideFixture,
          sourceFixture: _wallSlideTake,
          rep: 1,
          nearSide: Side.left,
        ),
        throwsArgumentError,
      );
    });

    test('rejects rep 0', () {
      expect(() => wallSlideClip(0), throwsArgumentError);
    });

    test('rejects a hold exercise', () {
      final hold = ExerciseDefinition(
        id: 'wall_slide',
        cameraView: CameraView.front,
        movement: HoldDefinition(
          driver: wallSlide.movement.driver,
          comparison: Comparison.greaterThan,
          level: 1,
          status: ThresholdStatus.provisional,
          source: 'test',
        ),
      );
      expect(
        () => makeDemonstration(
          exercise: hold,
          fixture: wallSlideFixture,
          sourceFixture: _wallSlideTake,
          rep: 1,
        ),
        throwsArgumentError,
      );
    });
  });
}
