import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';

/// Regression tests for the squat's takes of 9 Dec 2026 (squat_side_v1,
/// iPhone 16 Plus, front camera, developer, left side near, arms held
/// forward; E1). Rep levels and both thresholds were tuned on takes 1, 3 and
/// 5 (and, for trunk lean, the REHAB24-6 tuning subjects) and committed; the
/// held-out takes 2, 4 and 6 were then run once (E1 step 5, D26, D50,
/// docs/evaluation/o3-squat.md) and committed after that run.
///
/// Every take follows the script: 5 ordinary reps, 3 trunk-lean reps, 3
/// partial-depth reps (takes 5 and 6 with mild faults). Take 3 was
/// re-recorded after take 6, because the first take 3 had 12 reps.
///
/// Both cues failed the held-out criterion (they fired on 39% and 32% of
/// held-out correct reps, against at most 10%), so the shipped squat has no
/// enabled rule and flags nothing. The tuned thresholds below are the ones
/// the held-out run tested (`squat.json` keeps them in each rule's source);
/// `partialDepth` and `trunkLean` are the reps whose rule statistic is past
/// them, as the tuning and held-out tables report (tool/evaluate.dart). They
/// lock those figures, so a change to the levels, the measures or the
/// smoother that moves them fails here. The trunk-lean results on ordinary
/// tuning reps are real, not errors: the developer's ordinary reps lean 32.6
/// to 54.9 degrees, and in take 1 every ordinary rep leans past 40.325.
///
/// Held-out take 6 counts 13 (two extra reps on the walk to the phone), so
/// its reps are not compared with the script and it has no rep results; the
/// two extra reps are not measurable at their bottom, so the D13 check
/// below covers the 11 scripted reps only.
const _tunedPartialDepth = 89.23;
const _tunedTrunkLean = 40.325;

const _takes = {
  '20261209T072931Z': (
    take: 1,
    set: TakeSet.tuning,
    count: 11,
    partialDepth: <int>[9, 10, 11],
    trunkLean: <int>[1, 2, 3, 4, 5, 6, 7, 8],
  ),
  '20261209T073218Z': (
    take: 2,
    set: TakeSet.heldOut,
    count: 11,
    partialDepth: <int>[10],
    trunkLean: <int>[6, 7, 8],
  ),
  '20261209T073944Z': (
    take: 3,
    set: TakeSet.tuning,
    count: 11,
    partialDepth: <int>[9, 10, 11],
    trunkLean: <int>[6, 7, 8],
  ),
  '20261209T073319Z': (
    take: 4,
    set: TakeSet.heldOut,
    count: 11,
    // Rep 7 is a trunk-lean rep (89.8 degrees at its deepest), counted in
    // the held-out table as a cue on a rep with a different fault.
    partialDepth: <int>[7, 9, 10, 11],
    trunkLean: <int>[6, 7, 8],
  ),
  '20261209T073457Z': (
    take: 5,
    set: TakeSet.tuning,
    count: 11,
    partialDepth: <int>[9, 10, 11],
    trunkLean: <int>[1, 6, 7],
  ),
  '20261209T073526Z': (
    take: 6,
    set: TakeSet.heldOut,
    count: 13,
    partialDepth: null,
    trunkLean: null,
  ),
};

void main() {
  late ExerciseDefinition squat;
  setUpAll(() async => squat = (await loadShipped()).exercises['squat']!);

  test('the six takes are committed and no other squat take', () {
    final names = Directory('test/fixtures/recorded')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n.startsWith('squat_side_v1_'))
        .toSet();
    expect(names, {
      for (final k in _takes.keys) 'squat_side_v1_front_developer_$k.json',
    });
  });

  for (final MapEntry(key: stamp, value: t) in _takes.entries) {
    group('take ${t.take} ($stamp)', () {
      late PoseFixture fixture;
      setUpAll(
        () => fixture = PoseFixture.decode(
          File(
            'test/fixtures/recorded/squat_side_v1_front_developer_$stamp.json',
          ).readAsStringSync(),
        ),
      );

      List<FrameResult> run() {
        final s = CoachingSession(exercise: squat, nearSide: Side.left);
        return [for (final f in fixture.frames) s.addFrame(f)];
      }

      List<int> pastTuned(String ruleId, double threshold) {
        final rule = squat.rules.firstWhere((r) => r.id == ruleId);
        final stats = ruleStatistics(
          exercise: squat,
          rule: rule,
          fixture: fixture,
          nearSide: Side.left,
        );
        return [
          for (final (i, v) in stats.indexed)
            if (v != null && v > threshold) i + 1,
        ];
      }

      test('notes give the take, its set and where they came from', () {
        final notes = fixture.header.notes;
        expect(notes, startsWith('Take ${t.take} of 6, '));
        expect(TakeSet.fromNotes(notes), t.set);
        expect(notes, contains("developer's take log"));
        expect(notes, contains('frames unchanged'));
      });

      test('counts ${t.count} reps; the script has 11 (FC-6)', () {
        expect(run().last.repCount, t.count);
        expect(fixture.labels.script.expectedRepCount, 11);
      });

      test('the shipped squat flags no rep: both rules are disabled', () {
        expect(squat.rules.where((r) => r.enabled), isEmpty);
        expect([
          for (final r in run())
            if (r.completedRep case final rep? when rep.flaggedRules.isNotEmpty)
              rep.number,
        ], isEmpty);
      });

      if (t.partialDepth case final reps?) {
        test('past the tuned partial-depth threshold: reps '
            '${reps.join(', ')}', () {
          expect(pastTuned('partial_depth', _tunedPartialDepth), reps);
        });
      }

      if (t.trunkLean case final reps?) {
        test('past the tuned trunk-lean threshold: reps '
            '${reps.join(', ')}', () {
          expect(pastTuned('trunk_lean', _tunedTrunkLean), reps);
        });
      }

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
            if (implausible > 0 && rep.number <= 11) lost.add(rep.number);
            implausible = 0;
            inRep = false;
          }
        }
        expect(lost, isEmpty);
      });
    });
  }
}
