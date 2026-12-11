// The reference logic of tool/personal_target.dart (exploratory personal
// reference check, docs/evaluation/personal-target-feasibility.md).
import 'package:test/test.dart';

import '../../tool/personal_target.dart'
    show Reference, deviations, median, thresholdAbove;

void main() {
  group('median', () {
    test('odd and even lengths, unsorted input', () {
      expect(median([3, 1, 2]), 2);
      expect(median([4, 1, 3, 2]), 2.5);
      expect(median([7]), 7);
    });

    test('nothing to take a median of is an error', () {
      expect(() => median([]), throwsArgumentError);
    });
  });

  group('deviations', () {
    // Lowest knee angles: larger is shallower, so the fault is "greater".
    const values = <double?>[70, 72, 68, 90, 71];

    test('first rep: rep 1 sets the reference and is not judged', () {
      expect(deviations(values, Reference.first, faultIsGreater: true), [
        null,
        2,
        -2,
        20,
        1,
      ]);
    });

    test('median of first 3: those three are not judged', () {
      expect(deviations(values, Reference.median3, faultIsGreater: true), [
        null,
        null,
        null,
        20,
        1,
      ]);
    });

    test('running median: each rep against the median of earlier reps', () {
      expect(
        deviations(values, Reference.running, faultIsGreater: true),
        // refs: -, 70, 71, 70, 71
        [null, 2, -3, 20, 0],
      );
    });

    test('unmeasured reps are skipped, and do not fill the reference', () {
      expect(
        deviations(
          [null, 70, null, 72, 68, 80],
          Reference.median3,
          faultIsGreater: true,
        ),
        [null, null, null, null, null, 10],
      );
      expect(
        deviations([null, 70, 75], Reference.first, faultIsGreater: true),
        [null, null, 5],
      );
    });

    test('a "lessThan" rule measures the deviation the other way', () {
      expect(
        deviations([1.0, 0.8, 1.3], Reference.first, faultIsGreater: false),
        [null, closeTo(0.2, 1e-9), closeTo(-0.3, 1e-9)],
      );
    });

    test('a rep exactly at the reference has no deviation', () {
      expect(deviations([70, 70], Reference.first, faultIsGreater: true), [
        null,
        0,
      ]);
    });
  });

  group('thresholdAbove', () {
    test('rounds the largest deviation up to a whole number', () {
      expect(thresholdAbove([1.2, null, 4.3, -2]), 5);
      expect(thresholdAbove([4.0]), 4);
    });

    test('at least 1, also with no deviations', () {
      expect(thresholdAbove([-3, -1]), 1);
      expect(thresholdAbove([null]), 1);
      expect(thresholdAbove([]), 1);
    });
  });
}
