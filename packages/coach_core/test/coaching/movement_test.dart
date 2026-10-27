import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

// Rep levels here are synthetic, for testing the mechanics only.
final knee = Measurement.fromJson({
  'type': 'jointAngle',
  'points': ['hip', 'knee', 'ankle'],
  'side': 'near',
});

RepCycle cycle({
  Direction direction = Direction.decreasing,
  double top = 150,
  double bottom = 100,
}) => RepCycle(
  driver: knee,
  direction: direction,
  topLevel: top,
  bottomLevel: bottom,
  status: ThresholdStatus.provisional,
  source: 'test',
);

/// Feeds [values] and returns the frame indexes that completed a rep.
List<int> run(RepCounter c, List<double?> values) => [
  for (final (i, v) in values.indexed)
    if (c.update(v)) i,
];

void main() {
  group('RepCounter, decreasing driver', () {
    test('counts one rep per full cycle', () {
      final c = RepCounter(cycle());
      final done = run(c, [170, 140, 120, 90, 80, 95, 130, 160]);
      expect(done, [7]);
      expect(c.count, 1);
      expect(c.phase, MovementPhase.top);
    });

    test('phases follow top → descending → bottom → ascending → top', () {
      final c = RepCounter(cycle());
      final phases = <MovementPhase>[];
      for (final v in <double>[170, 140, 90, 120, 160]) {
        c.update(v);
        phases.add(c.phase);
      }
      expect(phases, [
        MovementPhase.top,
        MovementPhase.descending,
        MovementPhase.bottom,
        MovementPhase.ascending,
        MovementPhase.top,
      ]);
    });

    test('waits for the top before counting (starting mid-rep)', () {
      final c = RepCounter(cycle());
      expect(c.phase, MovementPhase.waiting);
      expect(run(c, [90, 120, 140]), isEmpty);
      expect(c.phase, MovementPhase.waiting);
      expect(run(c, [160, 90, 160]), [2]);
    });

    test('jitter around either level never double-counts (hysteresis)', () {
      final c = RepCounter(cycle());
      final values = <double>[
        160, 151, 149, 151, 149, 151, // around the top level
        120, 101, 99, 101, 99, 101, 99, // around the bottom level
        120, 149, 151, 149, 151, // back up, jitter at the top
      ];
      expect(run(c, values).length, 1);
    });

    test('a descent that turns back before the bottom is not a rep', () {
      final c = RepCounter(cycle());
      expect(run(c, [160, 130, 110, 130, 160]), isEmpty);
      expect(c.phase, MovementPhase.top);
    });

    test('values exactly at a level count as reaching it', () {
      final c = RepCounter(cycle());
      expect(run(c, [150, 120, 100, 120, 150]), [4]);
    });

    test('null leaves the phase unchanged', () {
      final c = RepCounter(cycle());
      expect(run(c, [160, null, 120, null, 90, null, null, 160]), [7]);
    });

    test('a jump straight from top to bottom and back still counts', () {
      final c = RepCounter(cycle());
      expect(run(c, [160, 90, 160]), [2]);
    });

    test('reset', () {
      final c = RepCounter(cycle());
      run(c, [160, 90, 160]);
      c.reset();
      expect(c.count, 0);
      expect(c.phase, MovementPhase.waiting);
    });
  });

  group('RepCounter, increasing driver', () {
    test('counts with top below bottom', () {
      final c = RepCounter(
        cycle(direction: Direction.increasing, top: 0.2, bottom: 0.3),
      );
      expect(run(c, [0.0, 0.25, 0.5, 0.25, 0.1, 0.5, 0.1]), [4, 6]);
    });
  });

  group('RepCycle validation', () {
    test('levels must be ordered for the direction', () {
      expect(() => cycle(top: 100, bottom: 150), throwsFormatException);
      expect(() => cycle(top: 100, bottom: 100), throwsFormatException);
      expect(
        () => cycle(direction: Direction.increasing, top: 0.3, bottom: 0.2),
        throwsFormatException,
      );
      expect(() => cycle(top: double.nan), throwsFormatException);
    });
  });

  group('HoldTimer', () {
    HoldTimer timer() => HoldTimer(
      HoldDefinition(
        driver: knee,
        comparison: Comparison.lessThan,
        level: 100,
        status: ThresholdStatus.provisional,
        source: 'test',
      ),
    );
    Duration ms(int v) => Duration(milliseconds: v);

    test('accumulates time between consecutive in-position frames', () {
      final t = timer();
      t.update(ms(0), 90);
      t.update(ms(40), 90);
      t.update(ms(80), 95);
      expect(t.held, ms(80));
      expect(t.phase, MovementPhase.holding);
      expect(t.currentHold(ms(100)), ms(100));
    });

    test('out of position or not measurable pauses without adding the gap', () {
      final t = timer();
      t.update(ms(0), 90);
      t.update(ms(40), 90); // +40
      t.update(ms(80), 120); // out
      expect(t.phase, MovementPhase.waiting);
      t.update(ms(500), 90);
      t.update(ms(540), 90); // +40
      t.update(ms(580), null); // not measurable
      t.update(ms(1000), 90);
      t.update(ms(1040), 90); // +40
      expect(t.held, ms(120));
    });

    test('reset', () {
      final t = timer()
        ..update(ms(0), 90)
        ..update(ms(40), 90);
      t.reset();
      expect(t.held, Duration.zero);
      expect(t.phase, MovementPhase.waiting);
    });
  });

  group('MovementDefinition.fromJson', () {
    Map<String, Object?> reps() => {
      'type': 'reps',
      'driver': {
        'type': 'jointAngle',
        'points': ['hip', 'knee', 'ankle'],
        'side': 'near',
      },
      'direction': 'decreasing',
      'topLevel': 150,
      'bottomLevel': 100,
      'status': 'provisional',
      'source': 'test',
    };

    test('reps', () {
      final m = MovementDefinition.fromJson(reps()) as RepCycle;
      expect(m.topLevel, 150);
      expect(m.bottomLevel, 100);
      expect(m.direction, Direction.decreasing);
    });

    test('hold', () {
      final m =
          MovementDefinition.fromJson({
                ...reps(),
                'type': 'hold',
                'inPositionWhen': 'lessThan',
                'level': 100,
              })
              as HoldDefinition;
      expect(m.comparison, Comparison.lessThan);
      expect(m.level, 100);
    });

    test('rejects malformed data', () {
      for (final bad in [
        {...reps(), 'type': 'circle'},
        {...reps(), 'topLevel': null},
        {...reps(), 'direction': 'sideways'},
        {...reps(), 'status': 'guessed'},
        {...reps(), 'status': 'not_measurable_in_view'},
        {...reps()}..remove('source'),
        {...reps(), 'type': 'hold', 'inPositionWhen': 'equals', 'level': 1},
      ]) {
        expect(
          () => MovementDefinition.fromJson(bad),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });
  });
}
