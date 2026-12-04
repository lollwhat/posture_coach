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

    test('the approved reps (4 Dec)', () {
      String source(String id) {
        final c = DemonstrationClip.decode(
          File('../../assets/demos/$id.json').readAsStringSync(),
        );
        return '${c.sourceFixture} rep ${c.sourceRep}';
      }

      expect(source('wall_slide'), '$_wallSlideTake rep 5');
      expect(
        source('split_squat'),
        'split_squat_side_v2_front_developer_20261128T095831Z.json rep 5',
      );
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
