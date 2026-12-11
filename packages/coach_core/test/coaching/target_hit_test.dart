import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'shipped_exercises.dart';

/// Target mode's per-rep hit (D61): the first frame of a rep where the
/// good-rep target is reached.

TargetGuide _guide({required bool reached}) => TargetLine(
  y: 100,
  left: 0,
  right: 200,
  current: reached ? 1.4 : 1.0,
  target: 1.35,
  reached: reached,
);

final _reached = _guide(reached: true);
final _short = _guide(reached: false);

const _top = MovementPhase.top;
const _down = MovementPhase.descending;
const _bottom = MovementPhase.bottom;
const _up = MovementPhase.ascending;
const _waiting = MovementPhase.waiting;

/// Feeds [frames] to a new tracker and returns the hit of each frame.
List<bool> _hits(List<(TargetGuide?, MovementPhase)> frames) {
  final t = TargetHitTracker();
  return [for (final (g, p) in frames) t.update(g, p)];
}

/// Runs [exercise] over [fixture] as the live coach does (smoothed frame,
/// session context, phase after the frame) and returns, for each hit, the
/// number of the rep it falls in: the rep in progress, counted from 1.
List<int> _hitReps(
  ExerciseDefinition exercise,
  PoseFixture fixture, {
  Side? nearSide,
}) {
  final s = CoachingSession(exercise: exercise, nearSide: nearSide);
  final tracker = TargetHitTracker();
  final reps = <int>[];
  for (final f in fixture.frames) {
    final before = s.repCount;
    final r = s.addFrame(f);
    final guide = switch (r.smoothed) {
      final sm? => targetGuide(exercise, s.context, sm),
      null => null,
    };
    if (tracker.update(guide, r.phase)) reps.add(before + 1);
  }
  return reps;
}

PoseFixture _fixture(String name) => PoseFixture.decode(
  File('test/fixtures/recorded/$name.json').readAsStringSync(),
);

void main() {
  group('TargetHitTracker', () {
    test('hits on the first reached frame of a rep, once', () {
      expect(
        _hits([
          (_short, _top),
          (_short, _down),
          (_reached, _bottom),
          (_reached, _bottom),
          (_short, _up),
          (_reached, _bottom),
          (_short, _up),
        ]),
        [false, false, true, false, false, false, false],
      );
    });

    test('hits again in the next rep, after the top', () {
      expect(
        _hits([
          (_short, _top),
          (_reached, _bottom),
          (_short, _up),
          (_short, _top),
          (_short, _down),
          (_reached, _bottom),
        ]),
        [false, true, false, false, false, true],
      );
    });

    test('no hit in a rep that stays short of the target', () {
      expect(
        _hits([
          (_short, _top),
          (_short, _down),
          (_short, _bottom),
          (_short, _up),
          (_short, _top),
        ]),
        everyElement(isFalse),
      );
    });

    test('no hit before the start position has been seen', () {
      expect(_hits([(_reached, _waiting), (_reached, _waiting)]), [
        false,
        false,
      ]);
    });

    test('no hit on a frame with no guide', () {
      expect(_hits([(_short, _top), (null, _bottom), (_reached, _bottom)]), [
        false,
        false,
        true,
      ]);
    });

    test('a pause (back to waiting) arms it for the next rep', () {
      expect(
        _hits([
          (_short, _top),
          (_reached, _bottom),
          (_reached, _waiting),
          (_short, _top),
          (_reached, _bottom),
        ]),
        [false, true, false, false, true],
      );
    });

    test('never hits in a hold', () {
      expect(
        _hits([
          (_reached, MovementPhase.holding),
          (_reached, MovementPhase.holding),
        ]),
        [false, false],
      );
    });

    test('a hold has no guide, so no hit can come from it', () async {
      final table = await loadShipped();
      final holds = table.exercises.values.where(
        (e) => e.movement is HoldDefinition,
      );
      for (final e in holds) {
        expect(goodRepTarget(e), isNull, reason: e.id);
      }
    });
  });

  group('recorded takes (28 Nov 2026)', () {
    late ExerciseTable table;
    setUpAll(() async => table = await loadShipped());

    // Wall slide: the target is the counting level (partial_range is
    // disabled), so every counted rep hits, once.
    for (final stamp in [
      '20261128T085543Z',
      '20261128T085619Z',
      '20261128T085648Z',
      '20261128T085744Z',
      '20261128T085812Z',
      '20261128T085843Z',
    ]) {
      test('wall slide $stamp: every counted rep hits once', () {
        final exercise = table.exercises['wall_slide']!;
        final fixture = _fixture('wall_slide_front_v1_front_developer_$stamp');
        final s = CoachingSession(exercise: exercise);
        final counted = [
          for (final f in fixture.frames) s.addFrame(f).repCount,
        ].last;
        expect(counted, 11);
        final hits = _hitReps(exercise, fixture);
        expect(hits, [for (var r = 1; r <= counted; r++) r]);
      });
    }

    // Split squat: the target is the partial-depth threshold (110°), deeper
    // than the counting level (125°). Reps 9 to 11 of each take count but
    // stay shallower than 110° (the partial-depth cue flags them,
    // recorded_split_squat_28nov_test.dart), so they do not hit.
    for (final stamp in [
      '20261128T093940Z',
      '20261128T094034Z',
      '20261128T094115Z',
      '20261128T095555Z',
      '20261128T095831Z',
    ]) {
      test('split squat $stamp: reps 1 to 8 hit; the shallow counted reps '
          '9 to 11 do not', () {
        final exercise = table.exercises['split_squat']!;
        final fixture = _fixture('split_squat_side_v2_front_developer_$stamp');
        final hits = _hitReps(exercise, fixture, nearSide: Side.left);
        expect(hits, [for (var r = 1; r <= 8; r++) r]);
      });
    }

    test('split squat: a rep hits exactly when the partial-depth cue does '
        'not flag it, on all six takes', () {
      final exercise = table.exercises['split_squat']!;
      final names = Directory('test/fixtures/recorded')
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .where(
            (n) => n.startsWith('split_squat_side_v2_front_developer_20261128'),
          )
          .map((n) => n.substring(0, n.length - '.json'.length));
      expect(names, hasLength(6));
      for (final name in names) {
        final fixture = _fixture(name);
        final s = CoachingSession(exercise: exercise, nearSide: Side.left);
        final counted = <int>[];
        final flagged = <int>{};
        for (final f in fixture.frames) {
          if (s.addFrame(f).completedRep case final rep?) {
            counted.add(rep.number);
            if (rep.flaggedRules.contains('partial_depth')) {
              flagged.add(rep.number);
            }
          }
        }
        final hits = _hitReps(exercise, fixture, nearSide: Side.left);
        expect(hits.where(counted.contains), [
          for (final r in counted) ?(flagged.contains(r) ? null : r),
        ], reason: name);
      }
    });
  });

  group('LiveCoach', () {
    test('gives the guide and the hit with each coached frame', () async {
      final table = await loadShipped();
      final exercise = table.exercises['wall_slide']!;
      final fixture = _fixture(
        'wall_slide_front_v1_front_developer_20261128T085543Z',
      );
      final coach = LiveCoach(exercise: exercise);
      final hits = <int>[];
      var reps = 0;
      for (final f in fixture.frames) {
        final u = coach.addFrame(f.timestamp, f);
        if (u.result == null) {
          expect(u.target, isNull);
          expect(u.targetHit, isFalse);
        }
        if (u.targetHit) {
          hits.add(reps + 1);
          expect(u.target!.reached, isTrue);
        }
        if (u.result?.completedRep != null) reps++;
      }
      // The first rep goes by while framing settles (LiveCoachSettings
      // .readyAfter); every rep counted after that hits once.
      expect(reps, 10);
      expect(hits, [for (var r = 1; r <= reps; r++) r]);
    });

    test('no target and no hit before coaching starts', () async {
      final table = await loadShipped();
      final coach = LiveCoach(exercise: table.exercises['wall_slide']!);
      final u = coach.addFrame(Duration.zero, null);
      expect(u.stage, CoachStage.framing);
      expect(u.target, isNull);
      expect(u.targetHit, isFalse);
    });
  });
}
