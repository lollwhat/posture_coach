import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/set_comparison.dart';

const _focus = {
  'a': 'Keep your elbows level.',
  'b': 'Keep your elbows level.',
  'c': 'Keep your shoulders relaxed.',
};

ExerciseSummary _summary(
  List<List<String>> flags, {
  bool isHold = false,
  String exerciseId = 'wall_slide',
}) => ExerciseSummary(
  exerciseId: exerciseId,
  isHold: isHold,
  reps: [
    for (final (i, rules) in flags.indexed)
      RepResult(
        number: i + 1,
        completedAt: Duration(seconds: i + 1),
        flaggedRules: rules,
      ),
  ],
  held: isHold ? const Duration(seconds: 5) : Duration.zero,
);

void main() {
  test('the previous focus is counted once per rep across shared rules', () {
    final before = _summary([
      ['a', 'b'],
      ['c'],
      ['b'],
      [],
    ]);
    final now = _summary([
      ['unknown'],
      ['b'],
    ]);
    final result = compareSets([(null, before)], [(null, now)], _focus).single;

    expect(result.previousFocus, _focus['a']);
    expect(result.previous, (withoutCue: 1, total: 4, focusOccurrences: 2));
    expect(result.current, (withoutCue: 0, total: 2, focusOccurrences: 1));
  });

  test('compares two coached sides separately and presents focus only '
      'where it occurred in the previous set', () {
    final clean = _summary([[]]);
    final cued = _summary([
      ['a'],
    ]);
    final results = compareSets(
      [(Side.left, clean), (Side.right, cued)],
      [(Side.left, cued), (Side.right, clean)],
      _focus,
    );
    final [left, right] = results;
    expect(left.side, Side.left);
    expect(left.previous.withoutCue, 1);
    expect(left.current.withoutCue, 0);
    expect(left.previousFocus, isNull);
    expect(right.side, Side.right);
    expect(right.previous.withoutCue, 0);
    expect(right.current.withoutCue, 1);
    expect(right.previousFocus, _focus['a']);
    expect(right.current.focusOccurrences, 0);
  });

  test('skips an unavailable set, zero reps, holds, and a different '
      'exercise or unmatched side', () {
    final clean = _summary([[]]);
    final invalid = [
      _summary([]),
      _summary([], isHold: true),
      _summary([[]], exerciseId: 'other_exercise'),
    ];
    final left = [(Side.left, clean)];
    expect(compareSets(null, left, _focus), isEmpty);
    expect(compareSets([], left, _focus), isEmpty);
    expect(compareSets(left, [(Side.right, clean)], _focus), isEmpty);
    expect(compareSets(left, [(null, clean)], _focus), isEmpty);
    for (final summary in invalid) {
      expect(compareSets(left, [(Side.left, summary)], _focus), isEmpty);
      expect(compareSets([(Side.left, summary)], left, _focus), isEmpty);
    }
    final eligible = compareSets(
      [(Side.left, clean), (Side.right, invalid.first)],
      [(Side.left, clean), (Side.right, clean)],
      _focus,
    );
    expect(eligible.single.side, Side.left);
  });
}
