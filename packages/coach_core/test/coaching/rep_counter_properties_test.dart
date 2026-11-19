/// Property tests for the rep state machine (FC-6, D12).
///
/// `movement_test.dart` checks hand-written sequences. These tests feed
/// thousands of generated driver sequences (values near, on and between the
/// two levels, `null` frames and stream breaks) and compare the counter
/// with a small reference model: a rep is counted when the driver is back
/// at the top after reaching the bottom, and only after the top has been
/// seen since the start or the last break. They also check the hysteresis
/// directly: jitter that never reaches one of the levels counts nothing.
///
/// Generation uses a seeded [Random], so every run checks the same cases
/// and a failure names the case.
library;

import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

const _cases = 1000;
const _seeds = [1, 2, 3, 4];

// Levels are synthetic, for the mechanics only.
final _knee = Measurement.fromJson({
  'type': 'jointAngle',
  'points': ['hip', 'knee', 'ankle'],
  'side': 'near',
});

/// A stream event: a driver value (`null` = not measurable) or a break.
sealed class _Event {}

final class _Value extends _Event {
  _Value(this.v);
  final double? v;
  @override
  String toString() => '$v';
}

final class _Break extends _Event {
  @override
  String toString() => 'break';
}

RepCycle _randomCycle(math.Random r) {
  final direction = r.nextBool() ? Direction.decreasing : Direction.increasing;
  final a = 20 + r.nextDouble() * 140;
  final gap = 1 + r.nextDouble() * 60;
  return RepCycle(
    driver: _knee,
    direction: direction,
    topLevel: direction == Direction.decreasing ? a + gap : a,
    bottomLevel: direction == Direction.decreasing ? a : a + gap,
    status: ThresholdStatus.provisional,
    source: 'test',
  );
}

/// A value somewhere near the levels: often exactly on one, often just
/// either side, sometimes far out.
double _value(math.Random r, RepCycle c) {
  final lo = math.min(c.topLevel, c.bottomLevel);
  final hi = math.max(c.topLevel, c.bottomLevel);
  return switch (r.nextInt(6)) {
    0 => c.topLevel,
    1 => c.bottomLevel,
    2 => c.topLevel + (r.nextDouble() - 0.5) * 2,
    3 => c.bottomLevel + (r.nextDouble() - 0.5) * 2,
    4 => lo + r.nextDouble() * (hi - lo),
    _ => lo - 30 + r.nextDouble() * (hi - lo + 60),
  };
}

List<_Event> _events(math.Random r, RepCycle c) => [
  for (var i = 0, n = 1 + r.nextInt(40); i < n; i++)
    switch (r.nextInt(12)) {
      0 => _Value(null),
      1 => _Break(),
      _ => _Value(_value(r, c)),
    },
];

/// Reference model: indexes of the events that complete a rep.
List<int> _model(RepCycle c, List<_Event> events) {
  bool atTop(double v) =>
      c.direction == Direction.decreasing ? v >= c.topLevel : v <= c.topLevel;
  bool atBottom(double v) => c.direction == Direction.decreasing
      ? v <= c.bottomLevel
      : v >= c.bottomLevel;
  var armed = false, reachedBottom = false;
  final done = <int>[];
  for (final (i, e) in events.indexed) {
    switch (e) {
      case _Break():
        armed = reachedBottom = false;
      case _Value(v: null):
        break;
      case _Value(v: final v?):
        if (!armed) {
          armed = atTop(v);
        } else if (reachedBottom && atTop(v)) {
          done.add(i);
          reachedBottom = false;
        } else if (atBottom(v)) {
          reachedBottom = true;
        }
    }
  }
  return done;
}

/// What the counter did, in the form of [_model].
List<int> _actual(RepCounter counter, List<_Event> events) {
  final done = <int>[];
  for (final (i, e) in events.indexed) {
    switch (e) {
      case _Break():
        counter.breakContinuity();
      case _Value(:final v):
        if (counter.update(v)) done.add(i);
    }
  }
  return done;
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
  test('counts exactly the reps the reference model counts', () {
    _forCases((r, id) {
      final c = _randomCycle(r);
      final events = _events(r, c);
      final counter = RepCounter(c);
      final want = _model(c, events);
      final reason =
          '$id: ${c.direction.name} top ${c.topLevel} bottom '
          '${c.bottomLevel}, $events';
      expect(_actual(counter, events), want, reason: reason);
      expect(counter.count, want.length, reason: reason);
    });
  });

  test('jitter that never reaches the bottom counts no reps', () {
    _forCases((r, id) {
      final c = _randomCycle(r);
      final sign = c.direction == Direction.decreasing ? 1 : -1;
      // Strictly on the top side of the bottom level, crossing the top
      // level and the midpoint freely.
      final values = [
        c.topLevel + sign * 10,
        for (var i = 0; i < 40; i++)
          c.bottomLevel +
              sign *
                  (1e-6 +
                      r.nextDouble() *
                          (c.topLevel - c.bottomLevel).abs() *
                          1.5),
      ];
      final counter = RepCounter(c);
      values.forEach(counter.update);
      expect(counter.count, 0, reason: '$id: $values');
    });
  });

  test('jitter that never returns to the top counts no reps', () {
    _forCases((r, id) {
      final c = _randomCycle(r);
      final sign = c.direction == Direction.decreasing ? 1 : -1;
      final gap = (c.topLevel - c.bottomLevel).abs();
      // One visit to the top, then strictly below the top level, crossing
      // the bottom level and the midpoint freely.
      final values = [
        c.topLevel,
        for (var i = 0; i < 40; i++)
          c.topLevel - sign * (1e-6 + r.nextDouble() * gap * 1.5),
      ];
      final counter = RepCounter(c);
      values.forEach(counter.update);
      expect(counter.count, 0, reason: '$id: $values');
    });
  });

  test('null frames anywhere do not change which frames complete reps', () {
    _forCases((r, id) {
      final c = _randomCycle(r);
      final values = [for (var i = 0; i < 30; i++) _value(r, c)];
      final withNulls = <double?>[];
      final original = <int>[]; // index in withNulls of each original value
      for (final v in values) {
        while (r.nextInt(3) == 0) {
          withNulls.add(null);
        }
        original.add(withNulls.length);
        withNulls.add(v);
      }
      final plain = RepCounter(c), gappy = RepCounter(c);
      final a = [
        for (final (i, v) in values.indexed)
          if (plain.update(v)) original[i],
      ];
      final b = [
        for (final (i, v) in withNulls.indexed)
          if (gappy.update(v)) i,
      ];
      expect(b, a, reason: '$id: $withNulls');
    });
  });
}
