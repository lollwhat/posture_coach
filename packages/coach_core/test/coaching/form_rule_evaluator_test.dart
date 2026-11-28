import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'shipped_exercises.dart';

// Every threshold, minimum duration and cool-down in this file is
// SYNTHETIC: chosen only to exercise the evaluator's mechanics. None is a
// candidate form threshold, and none appears in the shipped JSON.

final front = MeasureContext(view: CameraView.front);

/// Test-only measurement: how far the left wrist is above the left
/// shoulder, in shoulder widths (shoulders fixed 100 px apart below).
Map<String, Object?> wristJson() => {
  'type': 'verticalOffset',
  'points': ['shoulder', 'wrist'],
  'side': 'left',
};

Map<String, Object?> ruleJson({
  String id = 'r',
  String evaluation = 'frame',
  List<String> phases = const ['bottom'],
  String comparison = 'greaterThan',
  double? threshold = 0.5,
  int? minMs = 100,
  int? coolMs = 1000,
  int priority = 1,
  String cue = 'c',
  String status = 'provisional',
}) => {
  'id': id,
  'evaluation': evaluation,
  'activePhases': phases,
  'measurement': wristJson(),
  'comparison': comparison,
  'threshold': threshold,
  'minDurationMs': minMs,
  'coolDownMs': coolMs,
  'priority': priority,
  'cue': cue,
  'highlight': [
    {'point': 'wrist', 'side': 'left'},
  ],
  'status': status,
  'source': 'synthetic, test only',
};

FormRule rule({
  String id = 'r',
  String evaluation = 'frame',
  List<String> phases = const ['bottom'],
  String comparison = 'greaterThan',
  double? threshold = 0.5,
  int? minMs = 100,
  int? coolMs = 1000,
  int priority = 1,
  String cue = 'c',
  String status = 'provisional',
}) => FormRule.fromJson(
  ruleJson(
    id: id,
    evaluation: evaluation,
    phases: phases,
    comparison: comparison,
    threshold: threshold,
    minMs: minMs,
    coolMs: coolMs,
    priority: priority,
    cue: cue,
    status: status,
  ),
);

/// A front-view frame with the left wrist [wrist] shoulder widths above the
/// left shoulder.
PoseFrame pose(int ms, double wrist) => PoseFrame(
  timestamp: Duration(milliseconds: ms),
  imageWidth: 480,
  imageHeight: 640,
  landmarks: {
    Joint.leftShoulder: Landmark(x: 300, y: 300, likelihood: 1),
    Joint.rightShoulder: Landmark(x: 200, y: 300, likelihood: 1),
    Joint.leftWrist: Landmark(x: 300, y: 300 - wrist * 100, likelihood: 1),
  },
);

FormRuleEvaluator evaluator(List<FormRule> rules, {int gapMs = 0}) =>
    FormRuleEvaluator(
      rules: rules,
      cueTexts: {'c': 'Cue C.', 'd': 'Cue D.'},
      context: front,
      cueGap: Duration(milliseconds: gapMs),
    );

/// Feeds frames every 40 ms from [startMs]; returns the times (ms) of cues
/// by rule id.
List<(int, String)> feed(
  FormRuleEvaluator e,
  List<double?> wrist, {
  int startMs = 0,
  MovementPhase phase = MovementPhase.bottom,
}) {
  final cues = <(int, String)>[];
  for (final (i, w) in wrist.indexed) {
    final ms = startMs + 40 * i;
    final u = e.update(
      at: Duration(milliseconds: ms),
      frame: w == null ? null : pose(ms, w),
      phase: phase,
    );
    if (u.cue case final c?) cues.add((ms, c.ruleId));
  }
  return cues;
}

void main() {
  group('FC-3: minimum duration', () {
    test('a single-frame spike never fires', () {
      final e = evaluator([rule()]);
      expect(feed(e, [0.0, 0.9, 0.0, 0.0, 0.9, 0.0]), isEmpty);
    });

    test('fires once the condition has held for the minimum duration', () {
      final e = evaluator([rule(minMs: 100)]);
      // Violating from 0 ms: 40 and 80 are too soon, 120 ms is >= 100.
      expect(feed(e, [0.9, 0.9, 0.9, 0.9]), [(120, 'r')]);
    });

    test('zero minimum duration fires on the first violating frame', () {
      final e = evaluator([rule(minMs: 0)]);
      expect(feed(e, [0.9]), [(0, 'r')]);
    });

    test('a break (not violating, not measurable, wrong phase) restarts', () {
      final e = evaluator([rule(minMs: 100)]);
      expect(feed(e, [0.9, 0.9, 0.0, 0.9, 0.9, null, 0.9, 0.9]), isEmpty);
      final e2 = evaluator([rule(minMs: 100)]);
      feed(e2, [0.9, 0.9]);
      feed(e2, [0.9], startMs: 80, phase: MovementPhase.top);
      expect(feed(e2, [0.9, 0.9], startMs: 120), isEmpty);
    });

    test('rules only read frames in their active phases', () {
      final e = evaluator([rule(minMs: 0)]);
      expect(feed(e, [0.9, 0.9], phase: MovementPhase.ascending), isEmpty);
    });
  });

  group('FC-5: cool-down and one cue at a time', () {
    test('a continuing violation is cued again only after the cool-down', () {
      final e = evaluator([rule(minMs: 0, coolMs: 200)]);
      // Frames 0..400 ms every 40 ms.
      final cues = feed(e, List.filled(11, 0.9));
      expect(cues.map((c) => c.$1), [0, 200, 400]);
    });

    test('only the highest-priority due cue is given', () {
      final e = evaluator([
        rule(id: 'low', priority: 5, minMs: 0, cue: 'd'),
        rule(id: 'high', priority: 1, minMs: 0),
      ]);
      expect(feed(e, [0.9]), [(0, 'high')]);
    });

    test('a lower-priority rule speaks while the higher one cools down', () {
      final e = evaluator([
        rule(id: 'high', priority: 1, minMs: 0, coolMs: 1000),
        rule(id: 'low', priority: 2, minMs: 0, coolMs: 1000, cue: 'd'),
      ]);
      expect(feed(e, [0.9, 0.9]), [(0, 'high'), (40, 'low')]);
    });

    test('cue gap keeps any two cues apart', () {
      final e = evaluator([
        rule(id: 'high', priority: 1, minMs: 0),
        rule(id: 'low', priority: 2, minMs: 0, cue: 'd'),
      ], gapMs: 100);
      expect(feed(e, [0.9, 0.9, 0.9, 0.9]), [(0, 'high'), (120, 'low')]);
    });

    test('the cue carries its text and highlight joints', () {
      final e = evaluator([rule(minMs: 0)]);
      final u = e.update(
        at: Duration.zero,
        frame: pose(0, 0.9),
        phase: MovementPhase.bottom,
      );
      expect(u.cue!.text, 'Cue C.');
      expect(u.cue!.highlight, {Joint.leftWrist});
    });
  });

  group('FC-7: per-rep flags', () {
    FormUpdate complete(FormRuleEvaluator e, int ms, double wrist) => e.update(
      at: Duration(milliseconds: ms),
      frame: pose(ms, wrist),
      phase: MovementPhase.top,
      repCompleted: true,
    );

    test('a rep records the rules that fired during it', () {
      final e = evaluator([
        rule(id: 'a', minMs: 0),
        rule(id: 'b', threshold: 2, minMs: 0),
      ]);
      feed(e, [0.9]);
      expect(complete(e, 100, 0).repFlags, ['a']);
      // The next rep is clean.
      feed(e, [0.0], startMs: 200);
      expect(complete(e, 300, 0).repFlags, isEmpty);
    });

    test('a rule in cool-down still flags the rep', () {
      final e = evaluator([rule(minMs: 0, coolMs: 100000)]);
      feed(e, [0.9]);
      complete(e, 40, 0);
      expect(feed(e, [0.9], startMs: 80), isEmpty); // no cue: cooling down
      expect(complete(e, 120, 0).repFlags, ['r']);
    });

    test('repFlags is null on frames that do not complete a rep', () {
      final e = evaluator([rule()]);
      final u = e.update(
        at: Duration.zero,
        frame: pose(0, 0),
        phase: MovementPhase.bottom,
      );
      expect(u.repFlags, isNull);
    });

    test('repMaximum checks the highest value over the rep', () {
      final e = evaluator([
        rule(
          id: 'range',
          evaluation: 'repMaximum',
          phases: const ['descending', 'bottom', 'ascending'],
          comparison: 'lessThan',
          threshold: 0.5,
          minMs: null,
        ),
      ]);
      // Peaks at 0.4: flagged at completion, with a cue.
      feed(e, [0.1, 0.3, 0.4, 0.2], phase: MovementPhase.ascending);
      final u = complete(e, 200, 0);
      expect(u.repFlags, ['range']);
      expect(u.cue?.ruleId, 'range');
      // Peaks at 0.6: clean.
      feed(e, [0.3, 0.6, 0.3], startMs: 300, phase: MovementPhase.bottom);
      expect(complete(e, 500, 0).repFlags, isEmpty);
    });

    test('a rep rule cue blocked by its cool-down is dropped, not queued', () {
      final e = evaluator([
        rule(
          id: 'depth',
          evaluation: 'repMinimum',
          phases: const ['bottom'],
          threshold: 0.2,
          minMs: null,
          coolMs: 1000,
        ),
      ]);
      feed(e, [0.5]);
      expect(complete(e, 40, 0).cue?.ruleId, 'depth');
      feed(e, [0.5], startMs: 80);
      final second = complete(e, 120, 0);
      expect(second.cue, isNull);
      expect(second.repFlags, ['depth']);
      // Nothing is given later either.
      expect(feed(e, [0.5, 0.5], startMs: 2000), isEmpty);
    });

    test('repMinimum checks the lowest value over the rep', () {
      final e = evaluator([
        rule(
          id: 'depth',
          evaluation: 'repMinimum',
          phases: const ['bottom'],
          threshold: 0.2,
          minMs: null,
        ),
      ]);
      feed(e, [0.5, 0.3, 0.5]);
      expect(complete(e, 200, 0).repFlags, ['depth']);
      feed(e, [0.5, 0.1, 0.5], startMs: 300);
      expect(complete(e, 500, 0).repFlags, isEmpty);
    });

    test('values outside active phases do not count toward the extreme', () {
      final e = evaluator([
        rule(
          evaluation: 'repMinimum',
          phases: const ['bottom'],
          threshold: 0.2,
          minMs: null,
        ),
      ]);
      feed(e, [0.0], phase: MovementPhase.top);
      feed(e, [0.5], startMs: 40);
      expect(complete(e, 100, 0).repFlags, ['r']);
    });
  });

  group('disabled rules', () {
    test('no threshold or not measurable in view: never fires', () {
      final e = evaluator([
        rule(id: 'none', threshold: null, minMs: null, coolMs: null),
        rule(id: 'nmv', status: 'not_measurable_in_view', minMs: 0),
      ]);
      expect(e.rules, isEmpty);
      expect(feed(e, List.filled(20, 5.0)), isEmpty);
    });
  });

  group('FormRule validation', () {
    test('an enabled rule needs a cool-down; a frame rule a duration', () {
      expect(() => rule(coolMs: null), throwsFormatException);
      expect(() => rule(minMs: null), throwsFormatException);
      expect(
        () => rule(evaluation: 'repMinimum', minMs: null),
        returnsNormally,
      );
      expect(
        () => rule(threshold: null, minMs: null, coolMs: null),
        returnsNormally,
      );
    });

    test('rejects malformed data', () {
      for (final bad in [
        {...ruleJson(), 'evaluation': 'sometimes'},
        {...ruleJson(), 'activePhases': <String>[]},
        {
          ...ruleJson(),
          'activePhases': ['middle'],
        },
        {...ruleJson(), 'comparison': 'about'},
        {...ruleJson(), 'priority': 1.5},
        {...ruleJson(), 'status': 'guessed'},
        {...ruleJson(), 'minDurationMs': -1},
        {
          ...ruleJson(),
          'highlight': [
            {'point': 'tail', 'side': 'left'},
          ],
        },
        {...ruleJson()}..remove('source'),
      ]) {
        expect(() => FormRule.fromJson(bad), throwsFormatException);
      }
    });

    test('evaluator needs a text for every enabled rule cue', () {
      expect(
        () => FormRuleEvaluator(
          rules: [rule(cue: 'missing')],
          cueTexts: const {},
          context: front,
        ),
        throwsArgumentError,
      );
    });
  });

  group('ExerciseDefinition with rules', () {
    Map<String, Object?> exercise(List<Map<String, Object?>> rules) => {
      'id': 'demo',
      'cameraView': 'front',
      'movement': {
        'type': 'reps',
        'driver': wristJson(),
        'direction': 'increasing',
        'topLevel': 0.2,
        'bottomLevel': 0.3,
        'status': 'provisional',
        'source': 'synthetic, test only',
      },
      'rules': rules,
      'cues': {'c': 'Cue C.'},
    };

    test('rejects repeated ids, unknown cues and near/far in front view', () {
      expect(
        () => ExerciseDefinition.fromJson(exercise([ruleJson(), ruleJson()])),
        throwsFormatException,
      );
      expect(
        () => ExerciseDefinition.fromJson(exercise([ruleJson(cue: 'x')])),
        throwsFormatException,
      );
      expect(
        () => ExerciseDefinition.fromJson(
          exercise([
            {
              ...ruleJson(),
              'highlight': [
                {'point': 'wrist', 'side': 'near'},
              ],
            },
          ]),
        ),
        throwsFormatException,
      );
    });
  });

  group('shipped rules', () {
    late ExerciseTable table;
    setUpAll(() async => table = await loadShipped());

    // Guard: no rule without a sourced threshold can fire. Since 28 Nov 2026
    // the one enabled rule is wall_slide/uneven_elbow_height, because its
    // source names the developer baseline and its date (D21, D26).
    final sourced = RegExp(
      r'baseline.*(\b\d{1,2} [A-Z][a-z]{2} 20\d\d\b|\b20\d\d-\d\d-\d\d\b)',
    );

    test('only rules with a sourced threshold are enabled', () {
      final enabled = <String>[];
      for (final e in table.exercises.values) {
        expect(e.rules, isNotEmpty, reason: e.id);
        for (final r in e.rules) {
          final id = '${e.id}/${r.id}';
          expect(r.source, isNotEmpty, reason: id);
          if (r.threshold == null) {
            expect(r.enabled, isFalse, reason: id);
            expect(r.minDuration, isNull, reason: id);
            expect(r.coolDown, isNull, reason: id);
          }
          if (r.enabled) {
            expect(r.source, matches(sourced), reason: '$id: unsourced');
            expect(
              r.source,
              isNot(contains('TODO(threshold)')),
              reason: '$id: unsourced',
            );
            expect(r.coolDown, isNotNull, reason: id);
            enabled.add(id);
          }
        }
      }
      expect(enabled, ['wall_slide/uneven_elbow_height']);
    });

    test('provisional rules without a threshold say its source is still '
        'needed; rules with one do not', () {
      for (final e in table.exercises.values) {
        for (final r in e.rules) {
          if (r.status != ThresholdStatus.provisional) continue;
          if (r.threshold == null) {
            expect(r.source, startsWith('TODO(threshold)'), reason: r.id);
          } else {
            expect(r.source, isNot(contains('TODO(threshold)')), reason: r.id);
          }
        }
      }
    });

    test('split squat trunk lean is not measurable in a side view', () {
      final lean = table.exercises['split_squat']!.rules.singleWhere(
        (r) => r.id == 'trunk_lean',
      );
      expect(lean.status, ThresholdStatus.notMeasurableInView);
    });

    // Smoke test: on every recorded fixture, the only cue or flag is the one
    // enabled rule (wall slide uneven elbows). Which wall slide reps it flags
    // is checked in test/fixtures/recorded_wall_slide_28nov_test.dart.
    test('smoke: only the sourced rule cues or flags on recorded fixtures', () {
      for (final file in Directory(
        'test/fixtures/recorded',
      ).listSync().whereType<File>()) {
        final f = PoseFixture.decode(file.readAsStringSync());
        final s = CoachingSession(
          exercise: table.exercises[f.header.exercise]!,
          // See coaching_session_test.dart for why the right side.
          nearSide: Side.right,
        );
        final allowed = f.header.exercise == 'wall_slide'
            ? {'uneven_elbow_height'}
            : <String>{};
        for (final frame in f.frames) {
          final cue = s.addFrame(frame).cue;
          if (cue != null) expect(allowed, contains(cue.ruleId));
        }
        for (final r in s.reps) {
          expect(allowed, containsAll(r.flaggedRules));
        }
      }
    });
  });

  // End to end on a real take, with a test-only depth threshold placed
  // between the scripted full-depth and half-depth reps of this one
  // recording. It shows the session flags the right reps; it is not a
  // candidate threshold (one person, one distance, one take).
  test(
    'FC-7 end to end: test-only depth rule flags the half-depth reps',
    () async {
      final f = PoseFixture.decode(
        File(
          'test/fixtures/recorded/'
          'split_squat_side_v1_front_developer_20261026T094146Z.json',
        ).readAsStringSync(),
      );
      final table = await loadShipped();
      final real = table.exercises['split_squat']!;
      final shipped = ExerciseDefinition(
        id: real.id,
        cameraView: real.cameraView,
        movement: real.movement,
        rules: [
          FormRule.fromJson({
            'id': 'partial_depth',
            'evaluation': 'repMinimum',
            'activePhases': ['descending', 'bottom', 'ascending'],
            'measurement': {
              'type': 'jointAngle',
              'points': ['hip', 'knee', 'ankle'],
              'side': 'near',
            },
            'comparison': 'greaterThan',
            'threshold': 96, // synthetic, test only
            'minDurationMs': null,
            'coolDownMs': 0, // synthetic, test only
            'priority': 1,
            'cue': 'lower_further',
            'highlight': [
              {'point': 'knee', 'side': 'near'},
            ],
            'status': 'provisional',
            'source': 'synthetic, test only',
          }),
        ],
        cues: real.cues,
      );
      final s = CoachingSession(exercise: shipped, nearSide: Side.right);
      f.frames.forEach(s.addFrame);
      final faults = f.labels.script.repFaults;
      expect(s.repCount, faults.length);
      for (final rep in s.reps) {
        expect(
          rep.flagged,
          faults[rep.number - 1] == 'partialDepth',
          reason: 'rep ${rep.number}',
        );
      }
    },
  );
}
