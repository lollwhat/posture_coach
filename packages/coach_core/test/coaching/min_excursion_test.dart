/// Tests for the minimum rep excursion (FC-6, D12): a cycle through both rep
/// levels counts only if it moves at least `RepCycle.minExcursion` down
/// (from the top peak before it to its deepest point) and back up (from
/// that point, on a frame at the top). Otherwise it is jitter, or a lowering
/// into a held position, and does not count.
///
/// Unit tests check hand-written sequences and the JSON field. The property
/// tests feed generated sequences (values near, on, between and beyond the
/// levels, `null` frames, stream breaks) and compare the counter with a
/// small reference model, and check directly that jitter moving less than
/// the minimum never counts and that a rep of exactly the minimum does.
///
/// Levels and excursions here are synthetic, for the mechanics only.
/// Generation uses a seeded [Random], so every run checks the same cases.
library;

import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

final _knee = Measurement.fromJson({
  'type': 'jointAngle',
  'points': ['hip', 'knee', 'ankle'],
  'side': 'near',
});

RepCycle _cycle({
  Direction direction = Direction.decreasing,
  double top = 129,
  double bottom = 125,
  double? min = 20,
}) => RepCycle(
  driver: _knee,
  direction: direction,
  topLevel: top,
  bottomLevel: bottom,
  minExcursion: min,
  status: ThresholdStatus.provisional,
  source: 'test',
);

/// Feeds [values] and returns the indexes that completed a rep.
List<int> _run(RepCounter c, List<double?> values) => [
  for (final (i, v) in values.indexed)
    if (c.update(v)) i,
];

Map<String, Object?> _json([Object? minExcursion]) => {
  'type': 'reps',
  'driver': {
    'type': 'jointAngle',
    'points': ['hip', 'knee', 'ankle'],
    'side': 'near',
  },
  'direction': 'decreasing',
  'topLevel': 150,
  'bottomLevel': 100,
  'minExcursion': ?minExcursion,
  'status': 'provisional',
  'source': 'test',
};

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
  final gap = 1 + r.nextDouble() * 20;
  return _cycle(
    direction: direction,
    top: direction == Direction.decreasing ? a + gap : a,
    bottom: direction == Direction.decreasing ? a : a + gap,
    min: r.nextInt(5) == 0 ? null : gap + 0.01 + r.nextDouble() * 30,
  );
}

/// Whole-number values from 25 beyond the top to 25 beyond the bottom, so
/// excursions often land exactly on the minimum's neighbours.
double _value(math.Random r, RepCycle c) {
  final lo = math.min(c.topLevel, c.bottomLevel);
  final hi = math.max(c.topLevel, c.bottomLevel);
  return switch (r.nextInt(4)) {
    0 => c.topLevel,
    1 => c.bottomLevel,
    _ => (lo - 25 + r.nextDouble() * (hi - lo + 50)).roundToDouble(),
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

/// Reference model, written in driver values rather than progress units: a
/// rep needs the top seen since the start or the last break, then the
/// bottom, then the top again. It must move at least the minimum from the
/// furthest-towards-start value of the top phase it left to its furthest
/// value away from that, and back from there by the minimum on a frame of
/// the following top phase, before that phase ends.
List<int> _model(RepCycle c, List<_Event> events) {
  final dec = c.direction == Direction.decreasing;
  bool atTop(double v) => dec ? v >= c.topLevel : v <= c.topLevel;
  bool atBottom(double v) => dec ? v <= c.bottomLevel : v >= c.bottomLevel;
  double towardsStart(double a, double b) =>
      dec ? math.max(a, b) : math.min(a, b);
  double towardsEnd(double a, double b) =>
      dec ? math.min(a, b) : math.max(a, b);
  var armed = false, reachedBottom = false, wasAtTop = false;
  double? peak, far, pending;
  final done = <int>[];
  for (final (i, e) in events.indexed) {
    switch (e) {
      case _Break():
        armed = reachedBottom = wasAtTop = false;
        pending = null;
      case _Value(v: null):
        break;
      case _Value(v: final v?):
        final top = atTop(v);
        if (!armed) {
          armed = top;
          if (top) peak = v;
        } else if (top) {
          final min = c.minExcursion;
          if (reachedBottom) {
            reachedBottom = false;
            if (min == null) {
              done.add(i);
            } else if ((peak! - far!).abs() >= min) {
              pending = far; // enough down; now it must come back up
            }
          }
          if (pending != null && (v - pending).abs() >= min!) {
            done.add(i);
            pending = null;
          }
          peak = wasAtTop ? towardsStart(peak!, v) : v;
        } else {
          pending = null;
          far = wasAtTop ? v : towardsEnd(far!, v);
          if (atBottom(v)) reachedBottom = true;
        }
        wasAtTop = armed && top;
    }
  }
  return done;
}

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
  for (final seed in [21, 22, 23, 24]) {
    final r = math.Random(seed);
    for (var i = 0; i < 1000; i++) {
      check(r, 'seed $seed case $i');
    }
  }
}

void main() {
  group('RepCounter with a minimum excursion', () {
    test('a rep of exactly the minimum each way counts', () {
      final c = RepCounter(_cycle());
      // Peak 140 at the top, lowest 120: 20 down; back to 140: 20 up.
      expect(_run(c, [135, 140, 128, 120, 124, 140]), [5]);
      expect(c.count, 1);
    });

    test('a rep back at the top is counted once it has come back up by the '
        'minimum', () {
      final c = RepCounter(_cycle());
      // At the top from 131, but 20 above the lowest only at 140.
      expect(_run(c, [140, 120, 131, 135, 139, 140, 150]), [5]);
      expect(c.count, 1);
      expect(c.phase, MovementPhase.top);
    });

    test('lowering into a hold and rising only partly back is not a rep', () {
      final c = RepCounter(_cycle());
      // Down 40 (enough), up only 15, then jitter around the hold.
      final done = _run(c, [160, 120, 130, 135, 128, 124, 131, 126, 130]);
      expect(done, isEmpty);
      expect(c.count, 0);
    });

    test('a rep that moved too little down is not counted however far it '
        'comes back up', () {
      final c = RepCounter(_cycle());
      expect(_run(c, [130, 124, 160]), isEmpty); // 6 down, 36 up
    });

    test('jitter across both levels that moves less does not count, and the '
        'counter is back at the top', () {
      final c = RepCounter(_cycle());
      // Standing at about 127, crossing 129 and 125 again and again.
      final done = _run(c, [130, 124, 130, 123, 131, 124, 130, 126, 130]);
      expect(done, isEmpty);
      expect(c.count, 0);
      expect(c.phase, MovementPhase.top);
    });

    test('the peak is the highest value of the top phase, not the frame '
        'that leaves it', () {
      final c = RepCounter(_cycle());
      expect(_run(c, [150, 130, 124, 150]), [3]); // 150 - 124 = 26 each way
    });

    test('a new top phase starts a new peak', () {
      final c = RepCounter(_cycle());
      // Rep 1 (150 to 110 and back to 130) counts at 130; rep 2 peaks at
      // 131 and reaches only 124: 7, jitter.
      expect(_run(c, [150, 110, 130, 131, 124, 160]), [2]);
    });

    test('a descent back to the top starts a new peak', () {
      final c = RepCounter(_cycle());
      // 160 at first, then a shallow dip and back to 130: the peak is now
      // 130, so going to 115 moves only 15.
      expect(_run(c, [160, 127, 130, 115, 160]), isEmpty);
    });

    test('a short cycle does not block the next real rep', () {
      final c = RepCounter(_cycle());
      expect(_run(c, [130, 124, 131, 150, 110, 150]), [5]); // 40 and 40
    });

    test('a break forgets the peak', () {
      final c = RepCounter(_cycle());
      _run(c, [160, 128]);
      c.breakContinuity();
      expect(_run(c, [130, 124, 160]), isEmpty);
    });

    test('works the same with an increasing driver', () {
      final c = RepCounter(
        _cycle(direction: Direction.increasing, top: 1, bottom: 1.3, min: 0.5),
      );
      // 0.9 to 1.35 is too small; 0.5 to 1.4 and back to 0.8 counts.
      expect(_run(c, [0.9, 1.35, 0.9, 0.5, 1.4, 0.8]), [5]);
    });
  });

  group('minExcursion in exercise data', () {
    test('absent or null means no minimum', () {
      expect(
        (MovementDefinition.fromJson(_json()) as RepCycle).minExcursion,
        isNull,
      );
      expect(
        (MovementDefinition.fromJson({..._json(), 'minExcursion': null})
                as RepCycle)
            .minExcursion,
        isNull,
      );
    });

    test('is read in driver units', () {
      final c = MovementDefinition.fromJson(_json(36)) as RepCycle;
      expect(c.minExcursion, 36);
    });

    test('must be a positive number', () {
      for (final bad in [0, -1, '36']) {
        expect(
          () => MovementDefinition.fromJson(_json(bad)),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });
  });

  group('properties', () {
    test('counts exactly the reps the reference model counts', () {
      _forCases((r, id) {
        final c = _randomCycle(r);
        final events = _events(r, c);
        final counter = RepCounter(c);
        final want = _model(c, events);
        final reason =
            '$id: ${c.direction.name} top ${c.topLevel} bottom '
            '${c.bottomLevel} min ${c.minExcursion}, $events';
        expect(_actual(counter, events), want, reason: reason);
        expect(counter.count, want.length, reason: reason);
      });
    });

    test('jitter that moves less than the minimum never counts, however '
        'often it crosses both levels', () {
      _forCases((r, id) {
        final c = _randomCycle(r);
        final gap = (c.topLevel - c.bottomLevel).abs();
        final min = c.minExcursion ?? gap + 5;
        final timed = _cycle(
          direction: c.direction,
          top: c.topLevel,
          bottom: c.bottomLevel,
          min: min,
        );
        final sign = timed.direction == Direction.decreasing ? 1 : -1;
        // All values inside a band narrower than the minimum that holds
        // both levels. [sign] points from the bottom level to the top.
        final width = gap + (min - gap) * 0.999;
        final start = timed.bottomLevel - sign * r.nextDouble() * (width - gap);
        final values = [
          timed.topLevel,
          for (var i = 0; i < 60; i++)
            switch (r.nextInt(4)) {
              0 => timed.topLevel,
              1 => timed.bottomLevel,
              _ => start + sign * r.nextDouble() * width,
            },
          timed.topLevel,
        ];
        final counter = RepCounter(timed);
        expect(
          _actual(counter, [for (final v in values) _Value(v)]),
          isEmpty,
          reason: '$id: $values',
        );
      });
    });

    test('a rep of exactly the minimum each way always counts', () {
      _forCases((r, id) {
        // Whole numbers, so the excursion is exactly the minimum.
        final direction = r.nextBool()
            ? Direction.decreasing
            : Direction.increasing;
        final sign = direction == Direction.decreasing ? 1 : -1;
        final top = 20.0 + r.nextInt(140), gap = 1 + r.nextInt(20);
        final min = (gap + r.nextInt(30)).toDouble();
        final timed = _cycle(
          direction: direction,
          top: top,
          bottom: top - sign * gap,
          min: min,
        );
        // The peak, at or past the top level, near enough that the rep
        // still reaches the bottom level; down by the minimum and back.
        final peak = top + sign * r.nextInt((min - gap).toInt() + 1);
        final values = [peak, peak - sign * min, peak];
        final counter = RepCounter(timed);
        expect(_actual(counter, [for (final v in values) _Value(v)]), [
          2,
        ], reason: '$id: $values');
      });
    });
  });
}
