import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

final _t0 = DateTime(2026, 11, 28, 9);

SavedPostureCheck check(
  double head, {
  int day = 0,
  Side side = Side.left,
  double shoulder = 0.08,
}) => SavedPostureCheck(
  checkedAt: _t0.add(Duration(days: day)),
  nearSide: side,
  captures: 3,
  values: {
    PostureMeasure.headAngle: head,
    PostureMeasure.shoulderAheadOfHip: shoulder,
  },
);

CaptureSummary summary(List<double?> values) => CaptureSummary.of(values);

PostureCaptureResult capture(double? head, double? shoulder) =>
    PostureCaptureResult(
      headAngle: summary(List.filled(20, head)),
      shoulderAheadOfHip: summary(List.filled(20, shoulder)),
    );

void main() {
  group('SavedPostureCheck', () {
    test('round-trips through JSON', () {
      final c = check(52.25, shoulder: -0.031);
      expect(SavedPostureCheck.fromJson(c.toJson()), c);
    });

    test('rejects malformed JSON', () {
      final json = check(50).toJson()..['nearSide'] = 'middle';
      expect(() => SavedPostureCheck.fromJson(json), throwsFormatException);
      final noValues = check(50).toJson()..['values'] = <String, Object?>{};
      expect(() => SavedPostureCheck.fromJson(noValues), throwsFormatException);
      final badMeasure = check(50).toJson()..['values'] = {'spineCurve': 1.0};
      expect(
        () => SavedPostureCheck.fromJson(badMeasure),
        throwsFormatException,
      );
    });

    test('rejects no captures, no values or a non-finite value', () {
      expect(
        () => SavedPostureCheck(
          checkedAt: _t0,
          nearSide: Side.left,
          captures: 0,
          values: {PostureMeasure.headAngle: 50},
        ),
        throwsArgumentError,
      );
      expect(
        () => SavedPostureCheck(
          checkedAt: _t0,
          nearSide: Side.left,
          captures: 3,
          values: const {},
        ),
        throwsArgumentError,
      );
      expect(
        () => SavedPostureCheck(
          checkedAt: _t0,
          nearSide: Side.left,
          captures: 3,
          values: {PostureMeasure.headAngle: double.nan},
        ),
        throwsArgumentError,
      );
    });

    test('fromCheck averages the captures and keeps n and side', () {
      final pc = PostureCheck([
        capture(50, 0.06),
        capture(52, 0.08),
        capture(54, 0.10),
      ]);
      final saved = SavedPostureCheck.fromCheck(
        pc,
        checkedAt: _t0,
        nearSide: Side.right,
      )!;
      expect(saved[PostureMeasure.headAngle], closeTo(52, 1e-9));
      expect(saved[PostureMeasure.shoulderAheadOfHip], closeTo(0.08, 1e-9));
      expect(saved.captures, 3);
      expect(saved.nearSide, Side.right);
    });

    test('fromCheck is null unless every capture gave both measures', () {
      final pc = PostureCheck([capture(50, 0.06), capture(52, null)]);
      expect(
        SavedPostureCheck.fromCheck(pc, checkedAt: _t0, nearSide: Side.left),
        isNull,
      );
    });
  });

  group('earlierChecks', () {
    test('only the same side, only before, newest first', () {
      final current = check(52, day: 3);
      final all = [
        check(51, day: 0),
        check(53, day: 2),
        check(60, day: 1, side: Side.right),
        current,
        check(55, day: 4),
      ];
      expect(
        [
          for (final c in earlierChecks(all, current))
            c[PostureMeasure.headAngle],
        ],
        [53, 51],
      );
    });

    test('a first check has none', () {
      final current = check(52);
      expect(earlierChecks([current], current), isEmpty);
    });
  });
}
