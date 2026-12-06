import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';

/// Regression tests for the six split squat takes of 28 Nov 2026
/// (split_squat_side_v2, iPhone 16 Plus, front camera, developer, left side
/// near, left foot forward). Rep levels and the partial-depth threshold were
/// tuned on takes 1, 3 and 5 only; 2, 4 and 6 are held out (D26,
/// docs/evaluation/o3-split-squat.md).
///
/// `handReps` is the hand count: knee-angle dips counted in the driver trace
/// (tool/rep_trace.dart --frames). `appReps` is what the app counts with the
/// shipped levels. They differ only on take 6 (see below). `flagged` is the
/// partial-depth result per rep, as reported in the O3 document; it locks
/// those figures to the shipped data, so a change to the levels, the rule or
/// the smoother that moves them fails here.
///
/// Take 6 (held out, mild) is a known miscount, kept as found: with the
/// leg-swap repair (M14, docs/evaluation/o3-split-squat-swap-repair.md) the
/// app counts 11, which matches the script by coincidence. Between good reps
/// 1 and 2 the knee rose only to 122 degrees, below the top level, so those
/// two reps count as one; the 10 clear dips of the trace are reps 1 to 10
/// (2.38 s to 14.54 s), and one 41 degree frame among implausible ones,
/// while walking to the phone, counts as rep 11 (17.79 s). Which scripted
/// rep each dip is cannot be told, so the take is not scored. Before the
/// repair (tag split-squat-pre-repair) it counted 9 with flags on reps 6 to
/// 8: ML Kit leg label swaps hid 2 of the dips
/// (docs/evaluation/split-squat-leg-swaps.md).
const _takes = {
  '20261128T093940Z': (
    take: 1,
    set: TakeSet.tuning,
    handReps: 11,
    appReps: 11,
    flagged: [9, 10, 11],
  ),
  '20261128T094034Z': (
    take: 2,
    set: TakeSet.heldOut,
    handReps: 11,
    appReps: 11,
    flagged: [9, 10, 11],
  ),
  '20261128T094115Z': (
    take: 3,
    set: TakeSet.tuning,
    handReps: 11,
    appReps: 11,
    flagged: [9, 10, 11],
  ),
  '20261128T095555Z': (
    take: 4,
    set: TakeSet.heldOut,
    handReps: 11,
    appReps: 11,
    flagged: [9, 10, 11],
  ),
  '20261128T095831Z': (
    take: 5,
    set: TakeSet.tuning,
    handReps: 11,
    appReps: 11,
    flagged: [9, 10, 11],
  ),
  '20261128T095253Z': (
    take: 6,
    set: TakeSet.heldOut,
    handReps: 10,
    appReps: 11,
    flagged: [7, 8, 9, 10],
  ),
};

/// Take 6's rep 11 is the walk to the phone, not a scripted rep.
const _tailReps = {'20261128T095253Z': 11};

void main() {
  late ExerciseDefinition splitSquat;
  setUpAll(
    () async => splitSquat = (await loadShipped()).exercises['split_squat']!,
  );

  test('all six takes are committed', () {
    final names = Directory('test/fixtures/recorded')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where(
          (n) => n.startsWith('split_squat_side_v2_front_developer_20261128'),
        )
        .toSet();
    expect(names, {
      for (final k in _takes.keys)
        'split_squat_side_v2_front_developer_$k.json',
    });
  });

  for (final MapEntry(key: stamp, value: t) in _takes.entries) {
    group('take ${t.take} ($stamp)', () {
      late PoseFixture fixture;
      setUpAll(
        () => fixture = PoseFixture.decode(
          File(
            'test/fixtures/recorded/split_squat_side_v2_front_developer_$stamp.json',
          ).readAsStringSync(),
        ),
      );

      List<FrameResult> run() {
        final s = CoachingSession(exercise: splitSquat, nearSide: Side.left);
        return [for (final f in fixture.frames) s.addFrame(f)];
      }

      test('notes give the take, its set and where they came from', () {
        final notes = fixture.header.notes;
        expect(notes, startsWith('Take ${t.take} of 6, '));
        expect(TakeSet.fromNotes(notes), t.set);
        expect(notes, contains("developer's take log"));
        expect(notes, contains('frames unchanged'));
      });

      if (t.appReps == t.handReps) {
        test('counts the hand-counted ${t.handReps} reps (FC-6)', () {
          expect(run().last.repCount, t.handReps);
          expect(t.handReps, fixture.labels.script.expectedRepCount);
        });
      } else {
        test('known miscount, kept as found: counts ${t.appReps} reps '
            '(hand count ${t.handReps}) (FC-6)', () {
          expect(run().last.repCount, t.appReps);
        });
      }

      test('partial-depth cue flags reps ${t.flagged.join(', ')} (O3)', () {
        final flagged = [
          for (final r in run())
            if (r.completedRep case final rep?
                when rep.flaggedRules.contains('partial_depth'))
              rep.number,
        ];
        expect(flagged, t.flagged);
      });

      test('every scripted rep is measured to its bottom: no implausible '
          'frame in its window (D13)', () {
        var implausible = 0;
        var inRep = false;
        final lost = <int>[];
        for (final r in run()) {
          if (r.phase != MovementPhase.top &&
              r.phase != MovementPhase.waiting) {
            inRep = true;
          }
          if (inRep && !r.plausible) implausible++;
          if (r.completedRep case final rep?) {
            if (implausible > 0 && rep.number != _tailReps[stamp]) {
              lost.add(rep.number);
            }
            implausible = 0;
            inRep = false;
          }
        }
        expect(lost, isEmpty);
      });
    });
  }
}
