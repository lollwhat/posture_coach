import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

RepResult _rep(int number, [List<String> flags = const []]) => RepResult(
  number: number,
  completedAt: Duration(seconds: number),
  flaggedRules: flags,
);

String _label(String ruleId) => switch (ruleId) {
  'elbow_asymmetry' => 'Elbows uneven',
  'trunk_lean' => 'Leaning',
  'trunk_lean_side' => 'Leaning',
  _ => fallbackHistoryLabel,
};

void main() {
  group('RepRow (D44)', () {
    test('one marker per rep, in order, cued where a rule flagged it', () {
      final row = RepRow.of([
        _rep(1),
        _rep(2, ['elbow_asymmetry']),
        _rep(3),
      ], _label);
      expect(row.markers, const [
        RepMarker(number: 1, cued: false),
        RepMarker(number: 2, cued: true),
        RepMarker(number: 3, cued: false),
      ]);
      expect(row.total, 3);
      expect(row.withoutCue, 2);
    });

    test('cued reps are grouped by history label, in order of first cued '
        'rep', () {
      final row = RepRow.of([
        _rep(1, ['trunk_lean']),
        _rep(2),
        _rep(3),
        _rep(4),
        _rep(5),
        _rep(6, ['elbow_asymmetry']),
        _rep(7, ['elbow_asymmetry', 'trunk_lean']),
        _rep(8),
      ], _label);
      expect(row.cued, [
        CuedReps(label: 'Leaning', reps: [1, 7]),
        CuedReps(label: 'Elbows uneven', reps: [6, 7]),
      ]);
      expect(row.withoutCue, 5);
      expect(row.total, 8);
    });

    test('two rules with one label list a rep once', () {
      final row = RepRow.of([
        _rep(1, ['trunk_lean', 'trunk_lean_side']),
        _rep(2, ['trunk_lean_side']),
      ], _label);
      expect(row.cued, [
        CuedReps(label: 'Leaning', reps: [1, 2]),
      ]);
    });

    test('an unlabelled rule uses the fallback label, never its id', () {
      final row = RepRow.of([
        _rep(1, ['unknown_rule']),
      ], _label);
      expect(row.cued.single.label, fallbackHistoryLabel);
    });

    test('no reps (a hold, or a set ended before any rep) gives an empty '
        'row', () {
      final row = RepRow.of(const [], _label);
      expect(row.markers, isEmpty);
      expect(row.cued, isEmpty);
      expect(row.total, 0);
      expect(row.withoutCue, 0);
    });

    test('no cued reps gives no groups and every rep without a cue', () {
      final row = RepRow.of([_rep(1), _rep(2)], _label);
      expect(row.cued, isEmpty);
      expect(row.withoutCue, 2);
    });

    test('markers and groups cannot be changed', () {
      final row = RepRow.of([
        _rep(1, ['trunk_lean']),
      ], _label);
      expect(
        () => row.markers.add(const RepMarker(number: 2, cued: false)),
        throwsUnsupportedError,
      );
      expect(() => row.cued.clear(), throwsUnsupportedError);
      expect(() => row.cued.single.reps.add(3), throwsUnsupportedError);
    });
  });
}
