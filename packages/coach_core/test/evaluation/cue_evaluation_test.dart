import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

RepObservation rep(int n, String? fault, double? stat) =>
    RepObservation(number: n, fault: fault, statistic: stat);

void main() {
  group('TakeSet.fromNotes (D26 split)', () {
    test('reads tuning and held-out, in any case, with or without hyphen', () {
      expect(TakeSet.fromNotes('take 3 of 6, tuning'), TakeSet.tuning);
      expect(TakeSet.fromNotes('take 4 of 6, held-out'), TakeSet.heldOut);
      expect(TakeSet.fromNotes('Held out, mild faults'), TakeSet.heldOut);
      expect(TakeSet.fromNotes('TUNING'), TakeSet.tuning);
    });

    test('no set word gives null', () {
      expect(TakeSet.fromNotes(''), isNull);
      expect(TakeSet.fromNotes('retuning the phone'), isNull);
    });

    test('both words is an error, never silently one set', () {
      expect(
        () => TakeSet.fromNotes('tuning, then held-out'),
        throwsFormatException,
      );
    });
  });

  group('RepRelabel', () {
    test('parses exclude and relabel', () {
      final r = RepRelabel.fromJson({
        'reason': 'lost count at rep 7',
        'exclude': [7],
        'relabel': {'9': null, '10': 'partialDepth'},
      });
      expect(r.exclude, {7});
      expect(r.relabel, {9: null, 10: 'partialDepth'});
    });

    test('needs a reason', () {
      expect(
        () => RepRelabel.fromJson({
          'exclude': [1],
        }),
        throwsFormatException,
      );
    });

    test('rejects unknown keys, overlaps and rep 0', () {
      expect(
        () => RepRelabel.fromJson({'reason': 'x', 'drop': []}),
        throwsFormatException,
      );
      expect(
        () => RepRelabel.fromJson({
          'reason': 'x',
          'exclude': [2],
          'relabel': {'2': null},
        }),
        throwsFormatException,
      );
      expect(
        () => RepRelabel.fromJson({
          'reason': 'x',
          'exclude': [0],
        }),
        throwsFormatException,
      );
    });
  });

  test('faultForRule converts snake_case rule ids to script labels', () {
    expect(faultForRule('partial_depth'), 'partialDepth');
    expect(faultForRule('uneven_elbow_height'), 'unevenElbowHeight');
  });

  group('observeTake on a recorded split squat take', () {
    final file = File(
      'test/fixtures/recorded/'
      // 28 Nov 2026 take 1 (tuning), counted 11 of 11 with the shipped levels.
      'split_squat_side_v2_front_developer_20261128T093940Z.json',
    );
    late PoseFixture fixture;
    late ExerciseDefinition exercise;
    late FormRule rule;
    setUpAll(() {
      fixture = PoseFixture.decode(file.readAsStringSync());
      exercise = ExerciseDefinition.fromJson(
        jsonDecode(
              File(
                '../../assets/exercises/split_squat.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>,
      );
      rule = exercise.rules.firstWhere((r) => r.id == 'partial_depth');
    });

    test('script labels by position when the count matches', () {
      final t = observeTake(
        name: 'a',
        exercise: exercise,
        rule: rule,
        fixture: fixture,
      );
      expect(t.aligned, isTrue);
      expect(t.reps.map((r) => r.fault), fixture.labels.script.repFaults);
      expect(t.reps.map((r) => r.number), List.generate(11, (i) => i + 1));
    });

    test('relabel changes and excludes reps by script number', () {
      final t = observeTake(
        name: 'a',
        exercise: exercise,
        rule: rule,
        fixture: fixture,
        relabel: RepRelabel(
          exclude: {2},
          relabel: {9: null, 1: 'partialDepth'},
          reason: 'test',
        ),
      );
      expect(t.excludedReps, 1);
      expect(t.reps.map((r) => r.number), isNot(contains(2)));
      expect(t.reps.firstWhere((r) => r.number == 1).fault, 'partialDepth');
      expect(t.reps.firstWhere((r) => r.number == 9).fault, isNull);
    });

    test('a relabel past the last rep is an error', () {
      expect(
        () => observeTake(
          name: 'a',
          exercise: exercise,
          rule: rule,
          fixture: fixture,
          relabel: RepRelabel(exclude: {12}, reason: 'test'),
        ),
        throwsArgumentError,
      );
    });

    test('a miscounted take gives no reps rather than a guessed match', () {
      // The right side near makes the shipped levels count nothing here.
      final t = observeTake(
        name: 'a',
        exercise: exercise,
        rule: rule,
        fixture: fixture,
        nearSide: Side.right,
      );
      expect(t.countedReps, isNot(t.expectedReps));
      expect(t.aligned, isFalse);
      expect(t.reps, isEmpty);
    });

    test('a take cut short (some reps, not all) gives no reps either', () {
      final short = fixture.trimmedAt(
        fixture.duration * 0.6,
        reason: 'test: fewer reps than the script',
      );
      final t = observeTake(
        name: 'a',
        exercise: exercise,
        rule: rule,
        fixture: short,
      );
      expect(t.countedReps, inInclusiveRange(1, t.expectedReps - 1));
      expect(t.aligned, isFalse);
      expect(t.reps, isEmpty);
    });

    test('a take of another exercise is refused', () {
      final wall = ExerciseDefinition.fromJson(
        jsonDecode(
              File('../../assets/exercises/wall_slide.json').readAsStringSync(),
            )
            as Map<String, Object?>,
      );
      expect(
        () => observeTake(
          name: 'a',
          exercise: wall,
          rule: wall.rules.first,
          fixture: fixture,
          minDuration: Duration.zero,
        ),
        throwsArgumentError,
      );
    });
  });

  group('CueAgreement', () {
    final reps = [
      rep(1, null, 1), // ordinary, quiet at 5
      rep(2, null, 6), // ordinary, flagged
      rep(3, 'x', 7), // target, caught
      rep(4, 'x', 2), // target, missed
      rep(5, 'x', null), // target, unmeasurable: never fires
      rep(6, 'y', 9), // other fault, flagged
      rep(7, 'y', 3), // other fault, quiet
    ];
    final a = CueAgreement.of(
      reps,
      targetFault: 'x',
      comparison: Comparison.greaterThan,
      threshold: 5,
    );

    test('tallies each kind of rep separately', () {
      expect(a.caught, 1);
      expect(a.missed, 2);
      expect(a.falseOnOrdinary, 1);
      expect(a.cleanOrdinary, 1);
      expect(a.firedOnOther, 1);
      expect(a.quietOnOther, 1);
      expect(a.total, 7);
    });

    test('rates: catch on targets, false cue on ordinary reps only', () {
      expect(a.catchRate.value, closeTo(1 / 3, 1e-12));
      expect(a.falseCueRate.value, 0.5);
      expect(a.otherFaultRate.value, 0.5);
      expect(a.negativeFireRate.value, 0.5);
      expect(a.youden, closeTo(1 / 3 - 0.5, 1e-12));
    });

    test('a statistic equal to the threshold does not fire (strict)', () {
      expect(fires(Comparison.greaterThan, 5, 5), isFalse);
      expect(fires(Comparison.lessThan, 5, 5), isFalse);
      expect(fires(Comparison.lessThan, 4.9, 5), isTrue);
      expect(fires(Comparison.greaterThan, null, -1e9), isFalse);
    });
  });

  group('tuneThreshold', () {
    test('separable reps: the chosen threshold splits them perfectly', () {
      final reps = [
        rep(1, null, 1),
        rep(2, null, 2),
        rep(3, 'other', 3),
        rep(4, 'x', 8),
        rep(5, 'x', 9),
      ];
      final r = tuneThreshold(
        reps,
        targetFault: 'x',
        comparison: Comparison.greaterThan,
      );
      expect(r.chosen.threshold, 5.5);
      expect(r.chosen.agreement.youden, 1);
      expect(r.trials.map((t) => t.threshold), [1.5, 2.5, 5.5, 8.5]);
    });

    test('lessThan rules tune the other way round', () {
      final reps = [rep(1, null, 9), rep(2, null, 8), rep(3, 'x', 1)];
      final r = tuneThreshold(
        reps,
        targetFault: 'x',
        comparison: Comparison.lessThan,
      );
      expect(r.chosen.threshold, 4.5);
      expect(r.chosen.agreement.catchRate.value, 1);
      expect(r.chosen.agreement.falseCueRate.value, 0);
    });

    test('ties on J go to fewer flagged negatives', () {
      // Candidates 1.5, 3.5, 7.5. At 1.5: catch 2/2, negatives 1/2 flagged,
      // J = 0.5. At 7.5: catch 1/2, negatives 0/2, J = 0.5. At 3.5: J = 0.
      final r = tuneThreshold(
        [rep(1, 'x', 10), rep(2, 'x', 2), rep(3, null, 1), rep(4, null, 5)],
        targetFault: 'x',
        comparison: Comparison.greaterThan,
      );
      expect(r.trials.map((t) => t.agreement.youden), [0.5, 0, 0.5]);
      expect(r.chosen.threshold, 7.5);
    });

    test('refuses tuning without both kinds of rep or two values', () {
      expect(
        () => tuneThreshold(
          [rep(1, null, 1), rep(2, null, 2)],
          targetFault: 'x',
          comparison: Comparison.greaterThan,
        ),
        throwsArgumentError,
      );
      expect(
        () => tuneThreshold(
          [rep(1, 'x', 1), rep(2, 'x', 2)],
          targetFault: 'x',
          comparison: Comparison.greaterThan,
        ),
        throwsArgumentError,
      );
      expect(
        () => tuneThreshold(
          [rep(1, 'x', 1), rep(2, null, 1)],
          targetFault: 'x',
          comparison: Comparison.greaterThan,
        ),
        throwsArgumentError,
      );
    });
  });
}
