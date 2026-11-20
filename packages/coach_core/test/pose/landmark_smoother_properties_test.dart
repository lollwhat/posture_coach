/// Property tests for time-based EMA smoothing (PP-3).
///
/// The smoothing factor must depend on elapsed time, not on frame count
/// (CLAUDE.md, pose pipeline conventions). If that holds, a joint moving
/// towards a fixed position ends up in the same place after one long gap
/// as after the same time split into several shorter frames, whatever the
/// split. These tests check that on generated gaps, splits and time
/// constants, plus two consequences: the output never overshoots the raw
/// values, and frames where the joint is not measurable leave no trace.
///
/// Generation uses a seeded [Random], so every run checks the same cases
/// and a failure names the case.
library;

import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

const _cases = 1000;
const _seeds = [1, 2, 3, 4];

/// Pixels.
const _tolerance = 1e-9;

const _joint = Joint.leftWrist;

PoseFrame _frame(Duration at, Landmark? l) => PoseFrame(
  timestamp: at,
  imageWidth: 480,
  imageHeight: 640,
  landmarks: {_joint: ?l},
);

Landmark _lm(double x, double y, {double likelihood = 1}) =>
    Landmark(x: x, y: y, likelihood: likelihood);

Duration _us(int us) => Duration(microseconds: us);

/// [total] microseconds cut into [parts] positive pieces of random size.
List<int> _split(math.Random r, int total, int parts) {
  final cuts = <int>{};
  while (cuts.length < parts - 1) {
    cuts.add(1 + r.nextInt(total - 1));
  }
  final sorted = [0, ...cuts.toList()..sort(), total];
  return [for (var i = 1; i < sorted.length; i++) sorted[i] - sorted[i - 1]];
}

void _forCases(void Function(math.Random r, String id) check) {
  for (final seed in _seeds) {
    final r = math.Random(seed);
    for (var i = 0; i < _cases; i++) {
      check(r, 'seed $seed case $i');
    }
  }
}

void main() {
  test('one long gap and the same time in shorter frames give the same '
      'position', () {
    _forCases((r, id) {
      final tau = _us(10000 + r.nextInt(300000));
      final total = 1000 + r.nextInt(500000); // 1 ms to 0.5 s
      final parts = _split(r, total, 2 + r.nextInt(9));
      final start = _lm(r.nextDouble() * 480, r.nextDouble() * 640);
      final target = _lm(r.nextDouble() * 480, r.nextDouble() * 640);

      final once = LandmarkSmoother(timeConstant: tau)
        ..smooth(_frame(Duration.zero, start));
      final long = once.smooth(_frame(_us(total), target)).landmarks[_joint]!;

      final split = LandmarkSmoother(timeConstant: tau)
        ..smooth(_frame(Duration.zero, start));
      var t = 0;
      late Landmark short;
      for (final p in parts) {
        t += p;
        short = split.smooth(_frame(_us(t), target)).landmarks[_joint]!;
      }

      final reason = '$id: tau $tau, gap ${total}us as $parts';
      expect(short.x, closeTo(long.x, _tolerance), reason: reason);
      expect(short.y, closeTo(long.y, _tolerance), reason: reason);
    });
  });

  test('output never leaves the range of the raw positions so far', () {
    _forCases((r, id) {
      final s = LandmarkSmoother(timeConstant: _us(10000 + r.nextInt(300000)));
      var t = 0;
      var lo = double.infinity, hi = double.negativeInfinity;
      for (var f = 0; f < 30; f++) {
        t += 1 + r.nextInt(500000);
        final x = r.nextDouble() * 480;
        lo = math.min(lo, x);
        hi = math.max(hi, x);
        final out = s.smooth(_frame(_us(t), _lm(x, 0))).landmarks[_joint]!;
        expect(
          out.x,
          inInclusiveRange(lo - _tolerance, hi + _tolerance),
          reason: '$id frame $f',
        );
      }
    });
  });

  test('frames where the joint is not measurable leave no trace', () {
    _forCases((r, id) {
      final tau = _us(10000 + r.nextInt(300000));
      final withGaps = LandmarkSmoother(timeConstant: tau);
      final without = LandmarkSmoother(timeConstant: tau);
      var t = 0;
      for (var f = 0; f < 30; f++) {
        t += 1 + r.nextInt(100000);
        final at = _us(t);
        final kind = r.nextInt(4);
        if (kind == 0) {
          // Missing, low likelihood or non-finite: not measurable.
          final unusable = switch (r.nextInt(3)) {
            0 => null,
            1 => _lm(r.nextDouble() * 480, 0, likelihood: 0.1),
            _ => _lm(double.nan, 0),
          };
          withGaps.smooth(_frame(at, unusable));
          continue;
        }
        final l = _lm(r.nextDouble() * 480, r.nextDouble() * 640);
        final a = withGaps.smooth(_frame(at, l)).landmarks[_joint]!;
        final b = without.smooth(_frame(at, l)).landmarks[_joint]!;
        expect((a.x, a.y), (b.x, b.y), reason: '$id frame $f');
      }
    });
  });
}
