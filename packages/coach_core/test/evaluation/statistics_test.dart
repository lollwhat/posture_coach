import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

void main() {
  group('Proportion (Wilson 95%)', () {
    // Reference values from the closed form (Brown, Cai and DasGupta, 2001,
    // eq. 4), z = 1.96.
    test('0 of 10', () {
      final ci = const Proportion(0, 10).wilson95!;
      expect(ci.$1, 0);
      expect(ci.$2, closeTo(0.2775, 1e-4));
    });

    test('5 of 10', () {
      final ci = const Proportion(5, 10).wilson95!;
      expect(ci.$1, closeTo(0.2366, 1e-4));
      expect(ci.$2, closeTo(0.7634, 1e-4));
    });

    test('10 of 10', () {
      final ci = const Proportion(10, 10).wilson95!;
      expect(ci.$1, closeTo(0.7225, 1e-4));
      expect(ci.$2, closeTo(1, 1e-12));
    });

    test('nothing to count gives null, not NaN', () {
      expect(const Proportion(0, 0).value, isNull);
      expect(const Proportion(0, 0).wilson95, isNull);
    });
  });

  group('Kappa (Cohen, 1960)', () {
    test('textbook 2×2 table', () {
      // po = 0.7, pe = 0.5, kappa = 0.4, SE = sqrt(0.21 / 12.5).
      final k = Kappa.binary(
        bothYes: 20,
        labelOnly: 5,
        appOnly: 10,
        bothNo: 15,
      );
      expect(k.n, 50);
      expect(k.observed, closeTo(0.7, 1e-12));
      expect(k.expected, closeTo(0.5, 1e-12));
      expect(k.value, closeTo(0.4, 1e-12));
      expect(k.standardError, closeTo(0.129615, 1e-6));
      expect(k.ci95!.$1, closeTo(0.4 - 1.959964 * 0.129615, 1e-5));
    });

    test('perfect agreement is 1 with a zero-width interval', () {
      final k = Kappa.binary(bothYes: 3, labelOnly: 0, appOnly: 0, bothNo: 8);
      expect(k.value, 1);
      expect(k.ci95, (1.0, 1.0));
    });

    test('agreement no better than chance is 0', () {
      final k = Kappa.binary(bothYes: 1, labelOnly: 1, appOnly: 1, bothNo: 1);
      expect(k.value, 0);
    });

    test(
      'undefined when both raters give one answer throughout, or no reps',
      () {
        expect(
          Kappa.binary(bothYes: 0, labelOnly: 0, appOnly: 0, bothNo: 4).value,
          isNull,
        );
        // One rater constant, the other not: defined, and 0.
        expect(
          Kappa.binary(bothYes: 0, labelOnly: 0, appOnly: 2, bothNo: 2).value,
          0,
        );
        expect(
          Kappa.binary(bothYes: 0, labelOnly: 0, appOnly: 0, bothNo: 0).value,
          isNull,
        );
      },
    );
  });

  test('median of odd, even and empty lists', () {
    expect(median([3, 1, 2]), 2);
    expect(median([4, 1, 3, 2]), 2.5);
    expect(median(<double>[]), isNull);
  });

  group('detectHolds (O1)', () {
    List<(Duration, double?)> series(List<double?> values) => [
      for (final (i, v) in values.indexed) (Duration(milliseconds: i * 100), v),
    ];

    test('finds still periods and skips movement between them', () {
      final holds = detectHolds(
        series([
          ...List.filled(25, 170.0), // 2.4 s still
          150, 130, 110, // moving
          ...List.generate(30, (i) => 100 + (i % 3).toDouble()), // 2.9 s
        ]),
      );
      expect(holds, hasLength(2));
      expect(holds[0].median, 170);
      expect(holds[0].start, Duration.zero);
      expect(holds[0].end, const Duration(milliseconds: 2400));
      expect(holds[1].median, 101);
      expect(holds[1].min, 100);
      expect(holds[1].max, 102);
    });

    test('a hold reports the median, not the mean', () {
      final holds = detectHolds(
        series([...List.filled(20, 100.0), ...List.filled(5, 103.0)]),
      );
      expect(holds.single.median, 100);
    });

    test('a short still period is not a hold', () {
      expect(detectHolds(series(List.filled(15, 90.0))), isEmpty);
    });

    test('an unmeasurable frame ends a run', () {
      final holds = detectHolds(
        series([...List.filled(15, 90.0), null, ...List.filled(15, 90.0)]),
      );
      expect(holds, isEmpty);
    });

    test('a slow drift past the range splits or ends the hold', () {
      final drift = series([for (var i = 0; i < 40; i++) 100 + i * 0.2]);
      final holds = detectHolds(drift);
      for (final h in holds) {
        expect(h.max - h.min, lessThanOrEqualTo(4));
      }
    });
  });

  group('AngleAgreement (O1)', () {
    final a = AngleAgreement([100, 92, 121], [98, 95, 120]);

    test('mean absolute error, largest error and bias', () {
      expect(a.differences, [2, -3, 1]);
      expect(a.meanAbsoluteError, 2);
      expect(a.maxAbsoluteError, 3);
      expect(a.bias, 0);
    });

    test('limits of agreement are bias ± 1.96 sample SD', () {
      // SD of 2, -3, 1 about 0: sqrt(14 / 2).
      expect(a.sdOfDifferences, closeTo(2.645751, 1e-6));
      expect(a.limitsOfAgreement!.$2, closeTo(1.959964 * 2.645751, 1e-5));
    });

    test('mismatched or empty lists are refused', () {
      expect(() => AngleAgreement([1], [1, 2]), throwsArgumentError);
      expect(() => AngleAgreement([], []), throwsArgumentError);
    });

    test('one pose has no limits of agreement', () {
      expect(AngleAgreement([1], [2]).limitsOfAgreement, isNull);
    });
  });

  test('TakeFrameRate on a recorded take', () {
    final f = PoseFixture.decode(
      File(
        'test/fixtures/recorded/'
        'split_squat_side_v2_front_developer_20261117T073602Z.json',
      ).readAsStringSync(),
    );
    final r = TakeFrameRate.of(f);
    expect(r.frames, f.frames.length);
    expect(
      r.meanFps,
      closeTo(
        f.frames.length /
            ((f.frames.last.timestamp - f.frames.first.timestamp)
                    .inMicroseconds /
                1e6),
        0.1,
      ),
    );
    var gap = Duration.zero;
    for (var i = 1; i < f.frames.length; i++) {
      final d = f.frames[i].timestamp - f.frames[i - 1].timestamp;
      if (d > gap) gap = d;
    }
    expect(r.longestGap, gap);
    expect(r.poseShare, f.framesWithPose / f.frames.length);
  });
}
