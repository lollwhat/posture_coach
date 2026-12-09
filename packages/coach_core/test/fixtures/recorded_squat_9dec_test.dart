import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';

/// Regression tests for the squat's tuning takes of 9 Dec 2026
/// (squat_side_v1, iPhone 16 Plus, front camera, developer, left side near,
/// arms held forward; E1). Rep levels and both thresholds were tuned on
/// takes 1, 3 and 5 (and, for trunk lean, the REHAB24-6 tuning subjects);
/// held-out takes 2, 4 and 6 stay outside the repository until the
/// held-out run (D26, D50, docs/evaluation/rehab24-6-plan.md).
///
/// Every take follows the script: 5 ordinary reps, 3 trunk-lean reps, 3
/// partial-depth reps (take 5 with mild faults). Take 3 was re-recorded
/// after take 6, because the first take 3 had 12 reps.
///
/// `flagged` is each rule's result per rep with the shipped data, as the
/// tuning tables report it (tool/evaluate.dart tune); it locks those figures,
/// so a change to the levels, a rule or the smoother that moves them fails
/// here. The trunk-lean flags on ordinary reps are real tuning results, not
/// errors: the developer's ordinary reps lean 32.6 to 54.9 degrees, and in
/// take 1 every ordinary rep leans past the threshold (40.325).
const _takes = {
  '20261209T072931Z': (
    take: 1,
    partialDepth: [9, 10, 11],
    trunkLean: [1, 2, 3, 4, 5, 6, 7, 8],
  ),
  '20261209T073944Z': (
    take: 3,
    partialDepth: [9, 10, 11],
    trunkLean: [6, 7, 8],
  ),
  '20261209T073457Z': (
    take: 5,
    partialDepth: [9, 10, 11],
    trunkLean: [1, 6, 7],
  ),
};

void main() {
  late ExerciseDefinition squat;
  setUpAll(() async => squat = (await loadShipped()).exercises['squat']!);

  test('only the three tuning takes are committed', () {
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

      List<int> flaggedBy(String rule) => [
        for (final r in run())
          if (r.completedRep case final rep?
              when rep.flaggedRules.contains(rule))
            rep.number,
      ];

      test('notes give the take, its set and where they came from', () {
        final notes = fixture.header.notes;
        expect(notes, startsWith('Take ${t.take} of 6, '));
        expect(TakeSet.fromNotes(notes), TakeSet.tuning);
        expect(notes, contains("developer's take log"));
        expect(notes, contains('frames unchanged'));
      });

      test('counts the scripted 11 reps (FC-6)', () {
        expect(run().last.repCount, 11);
        expect(fixture.labels.script.expectedRepCount, 11);
      });

      test('partial-depth cue flags reps ${t.partialDepth.join(', ')}', () {
        expect(flaggedBy('partial_depth'), t.partialDepth);
      });

      test('trunk-lean cue flags reps ${t.trunkLean.join(', ')}', () {
        expect(flaggedBy('trunk_lean'), t.trunkLean);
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
            if (implausible > 0) lost.add(rep.number);
            implausible = 0;
            inRep = false;
          }
        }
        expect(lost, isEmpty);
      });
    });
  }
}
