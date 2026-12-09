import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../coaching/exercise_test.dart' show exerciseJson;

final _t = DateTime(2026, 12, 10, 9);

ExerciseDefinition _exercise({List<String>? coachedSides}) =>
    ExerciseDefinition.fromJson({
      ...exerciseJson(id: 'lift'),
      'coachedSides': ?coachedSides,
    });

final _plain = _exercise();
final _oneSide = _exercise();
final _bothSides = _exercise(coachedSides: ['left', 'right']);

/// [reps] reps on [side], the rules in [flags] on each.
CompletedSet _side(
  Side? side,
  int reps, {
  List<String> flags = const [],
  Duration held = Duration.zero,
  bool isHold = false,
}) => CompletedSet(
  exerciseId: 'lift',
  exerciseName: 'Lift',
  startedAt: _t,
  finishedAt: _t.add(const Duration(minutes: 1)),
  isHold: isHold,
  held: held,
  coachedSide: side,
  reps: [
    for (var i = 1; i <= reps; i++)
      RepResult(
        number: i,
        completedAt: Duration(seconds: i),
        flaggedRules: flags,
      ),
  ],
);

final _tenReps = Dose(sets: 1, reps: 10, restSeconds: 30);
final _hold = Dose(sets: 1, holdSeconds: 20, restSeconds: 30);

/// R6, D29, D53: the side switch of a per-side set and when the set
/// reaches its target.
void main() {
  group('SetSides.of', () {
    test('not per side: no sides', () {
      final s = SetSides.of(_plain, perSide: false);
      expect(s.perSide, isFalse);
      expect(s.coached, isEmpty);
      expect(s.first, isNull);
      expect(s.selfPaced, isNull);
    });

    test('per side with one coached side: the right side is self-paced, '
        'as for the split squat (D29)', () {
      final s = SetSides.of(_oneSide, perSide: true);
      expect(s.coached, [Side.left]);
      expect(s.selfPaced, Side.right);
      expect(s.after(Side.left), isNull);
    });

    test('both sides coached: left, then right, nothing self-paced', () {
      final s = SetSides.of(_bothSides, perSide: true);
      expect(s.coached, [Side.left, Side.right]);
      expect(s.first, Side.left);
      expect(s.after(Side.left), Side.right);
      expect(s.after(Side.right), isNull);
      expect(s.selfPaced, isNull);
    });

    test('coached sides on an exercise that is not per side: the data '
        'disagree', () {
      expect(
        () => SetSides.of(_bothSides, perSide: false),
        throwsArgumentError,
      );
    });
  });

  group('reachedTarget', () {
    final both = SetSides.of(_bothSides, perSide: true);
    final one = SetSides.of(_oneSide, perSide: true);
    final none = SetSides.of(_plain, perSide: false);

    test('both coached sides at the target', () {
      final set = _side(Side.left, 10).withSecondSide(_side(Side.right, 10));
      expect(both.reachedTarget(set, _tenReps), isTrue);
    });

    test('not while the second side is missing or short', () {
      expect(both.reachedTarget(_side(Side.left, 10), _tenReps), isFalse);
      expect(
        both.reachedTarget(
          _side(Side.left, 10).withSecondSide(_side(Side.right, 9)),
          _tenReps,
        ),
        isFalse,
      );
      expect(
        both.reachedTarget(
          _side(Side.left, 9).withSecondSide(_side(Side.right, 10)),
          _tenReps,
        ),
        isFalse,
      );
    });

    test('a hold: each side held for the time', () {
      CompletedSet hold(Side side, int s) =>
          _side(side, 0, isHold: true, held: Duration(seconds: s));
      expect(
        both.reachedTarget(
          hold(Side.left, 20).withSecondSide(hold(Side.right, 20)),
          _hold,
        ),
        isTrue,
      );
      expect(
        both.reachedTarget(
          hold(Side.left, 20).withSecondSide(hold(Side.right, 19)),
          _hold,
        ),
        isFalse,
      );
    });

    test('one coached side: the self-paced side must be reported done', () {
      final coached = _side(Side.left, 10);
      expect(one.reachedTarget(coached, _tenReps), isFalse);
      expect(
        one.reachedTarget(
          coached.withOtherSide(
            const SelfReportedSide(side: Side.right, done: true),
          ),
          _tenReps,
        ),
        isTrue,
      );
      expect(
        one.reachedTarget(
          coached.withOtherSide(
            const SelfReportedSide(side: Side.right, done: false),
          ),
          _tenReps,
        ),
        isFalse,
      );
    });

    test('not per side: the set itself', () {
      expect(none.reachedTarget(_side(null, 10), _tenReps), isTrue);
      expect(none.reachedTarget(_side(null, 9), _tenReps), isFalse);
    });
  });

  group('a set with a second coached side', () {
    final set = _side(
      Side.left,
      3,
      flags: ['a'],
    ).withSecondSide(_side(Side.right, 2));

    test('keeps each side\'s reps, and counts both', () {
      expect(set.reps, hasLength(3));
      expect(set.secondSide!.reps, hasLength(2));
      expect(set.allReps, hasLength(5));
      final entry = ExerciseEntry(
        exerciseId: 'lift',
        exerciseName: 'Lift',
        startedAt: _t,
        sets: [set],
      );
      expect(entry.sets, hasLength(1));
      expect(entry.totalReps, 5);
      expect(entry.cleanReps, 2);
      expect(lastTimeFor('lift', [entry])!.total, 5);
    });

    test('adds both sides\' held time', () {
      final hold = _side(
        Side.left,
        0,
        isHold: true,
        held: seconds(20),
      ).withSecondSide(_side(Side.right, 0, isHold: true, held: seconds(15)));
      expect(hold.allHeld, seconds(35));
    });

    test('round-trips through JSON', () {
      final back = CompletedSet.fromJson(
        jsonDecode(jsonEncode(set.toJson())) as Map<String, Object?>,
      );
      expect(back.toJson(), set.toJson());
      expect(back.secondSide!.coachedSide, Side.right);
    });

    test('must be the other side of the same exercise', () {
      expect(
        () => _side(Side.left, 1).withSecondSide(_side(Side.left, 1)),
        throwsArgumentError,
      );
      expect(
        () => _side(null, 1).withSecondSide(_side(Side.right, 1)),
        throwsArgumentError,
      );
      expect(
        () => _side(Side.left, 1)
            .withOtherSide(const SelfReportedSide(side: Side.right, done: true))
            .withSecondSide(_side(Side.right, 1)),
        throwsArgumentError,
      );
      final other = CompletedSet(
        exerciseId: 'other',
        exerciseName: 'Other',
        startedAt: _t,
        finishedAt: _t,
        isHold: false,
        held: Duration.zero,
        reps: const [],
        coachedSide: Side.right,
      );
      expect(
        () => _side(Side.left, 1).withSecondSide(other),
        throwsArgumentError,
      );
    });

    test('counts in the routine summary: reps and the most frequent cue', () {
      final entry = ExerciseEntry(
        id: 1,
        exerciseId: 'lift',
        exerciseName: 'Lift',
        startedAt: _t,
        sets: [
          _side(
            Side.left,
            1,
          ).withSecondSide(_side(Side.right, 2, flags: ['b'])),
        ],
      );
      final summary = RoutineRunSummary.of(
        Routine(
          name: 'R',
          steps: [RoutineStep(exerciseId: 'lift', dose: _tenReps)],
        ),
        [StepOutcome(StepResult.done, entryId: 1)],
        entries: {1: entry},
      );
      expect(summary.reps, 3);
      expect(summary.sets, 1);
      expect(summary.mostFrequentCue?.ruleId, 'b');
      expect(summary.mostFrequentCue?.reps, 2);
    });
  });
}

Duration seconds(int s) => Duration(seconds: s);
