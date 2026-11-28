import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'shipped_exercises.dart';

Map<String, Object?> exerciseJson({
  String id = 'demo',
  String view = 'front',
  String side = 'left',
}) => {
  'id': id,
  'cameraView': view,
  'movement': {
    'type': 'reps',
    'driver': {
      'type': 'jointAngle',
      'points': ['hip', 'knee', 'ankle'],
      'side': side,
    },
    'direction': 'decreasing',
    'topLevel': 150,
    'bottomLevel': 100,
    'status': 'provisional',
    'source': 'test',
  },
};

void main() {
  group('shipped exercise data', () {
    late ExerciseTable table;
    setUpAll(() async => table = await loadShipped());

    test('loads under one rule-table version (RE-5)', () {
      expect(table.version, isNotEmpty);
      expect(table.exercises.keys, containsAll(['wall_slide', 'split_squat']));
    });

    test('wall slide is a front view; split squat a side view', () {
      expect(table.exercises['wall_slide']!.cameraView, CameraView.front);
      expect(table.exercises['split_squat']!.cameraView, CameraView.side);
      expect(table.exercises['split_squat']!.needsNearSide, isTrue);
    });

    test('rep levels are provisional and say where they came from', () {
      for (final e in table.exercises.values) {
        expect(e.movement.status, ThresholdStatus.provisional, reason: e.id);
        // Names a baseline and the date it was measured, e.g. "Increment 1
        // baseline fixtures, ... 17 Nov 2026" or "Developer baseline,
        // 28 Nov 2026".
        expect(e.movement.source, contains('baseline'), reason: e.id);
        expect(
          e.movement.source,
          matches(
            RegExp(r'\b\d{1,2} [A-Z][a-z]{2} 20\d\d\b|\b20\d\d-\d\d-\d\d\b'),
          ),
          reason: e.id,
        );
      }
    });
  });

  group('setup guidance (PP-1)', () {
    late ExerciseTable table;
    setUpAll(() async => table = await loadShipped());

    test('every shipped exercise has a name and setup steps', () {
      for (final e in table.exercises.values) {
        expect(e.name, isNot(e.id), reason: e.id);
        expect(e.setup.steps, isNotEmpty, reason: e.id);
        expect(
          e.setup.steps.join(' '),
          contains('phone upright'),
          reason: e.id,
        );
      }
    });

    test('split squat states the near side and the leading foot (D15)', () {
      final setup = table.exercises['split_squat']!.setup;
      expect(setup.leadingFoot, SideSelector.near);
      expect(setup.leadingFootFor(Side.left), Side.left);
      expect(setup.leadingFootFor(Side.right), Side.right);
      final steps = setup.stepsFor(Side.left).join(' ');
      expect(steps, contains('left side facing the phone'));
      expect(steps, contains('left foot forward'));
      expect(steps, isNot(contains('{')));
      expect(
        setup.stepsFor(Side.right).join(' '),
        contains('right foot forward'),
      );
      expect(() => setup.stepsFor(null), throwsArgumentError);
    });

    test('a front view cannot name near or far in its setup', () {
      expect(
        () => ExerciseDefinition.fromJson({
          ...exerciseJson(),
          'setup': {
            'steps': ['Turn your {near} side to the phone.'],
          },
        }),
        throwsFormatException,
      );
      expect(
        () => ExerciseDefinition.fromJson({
          ...exerciseJson(),
          'setup': {'leadingFoot': 'near', 'steps': <String>[]},
        }),
        throwsFormatException,
      );
    });

    test('split squat is coached with the left side to the camera, the side '
        'its rep levels were derived from (D15)', () {
      expect(table.exercises['split_squat']!.setup.nearSide, Side.left);
      expect(table.exercises['wall_slide']!.setup.nearSide, isNull);
    });

    test('every shipped side view names the side it is coached from', () {
      for (final e in table.exercises.values.where((e) => e.needsNearSide)) {
        expect(e.setup.nearSide, isNotNull, reason: e.id);
      }
    });

    test('the near side is left or right, and only in a side view', () {
      expect(
        SetupGuide.fromJson({
          'nearSide': 'right',
          'steps': <String>[],
        }).nearSide,
        Side.right,
      );
      expect(
        () => SetupGuide.fromJson({'nearSide': 'near', 'steps': <String>[]}),
        throwsFormatException,
      );
      expect(
        () => ExerciseDefinition.fromJson({
          ...exerciseJson(),
          'setup': {'nearSide': 'left', 'steps': <String>[]},
        }),
        throwsFormatException,
      );
      expect(
        ExerciseDefinition.fromJson({
          ...exerciseJson(view: 'side', side: 'near'),
          'setup': {'nearSide': 'left', 'steps': <String>[]},
        }).setup.nearSide,
        Side.left,
      );
    });

    test('the leading foot is near or far, never left or right', () {
      expect(
        () => SetupGuide.fromJson({'leadingFoot': 'left', 'steps': <String>[]}),
        throwsFormatException,
      );
    });
  });

  group('ExerciseDefinition', () {
    test('a front view cannot use near or far', () {
      expect(
        () => ExerciseDefinition.fromJson(exerciseJson(side: 'near')),
        throwsFormatException,
      );
      expect(
        () => ExerciseDefinition.fromJson(
          exerciseJson(view: 'side', side: 'near'),
        ),
        returnsNormally,
      );
    });

    // D34. Rule thresholds and timings below are SYNTHETIC test values.
    Map<String, Object?> withRule(
      Map<String, Object?> base, {
      String? repeatCue,
      String? confirmCue,
      int? coolDownMs,
      Map<String, String> cues = const {'c': 'C.'},
    }) => {
      ...base,
      'rules': [
        {
          'id': 'r',
          'evaluation': 'frame',
          'activePhases': ['bottom'],
          'measurement': {
            'type': 'jointAngle',
            'points': ['hip', 'knee', 'ankle'],
            'side': 'left',
          },
          'comparison': 'greaterThan',
          'threshold': 1,
          'minDurationMs': 0,
          'coolDownMs': coolDownMs,
          'priority': 1,
          'cue': 'c',
          'repeatCue': ?repeatCue,
          'confirmCue': ?confirmCue,
          'highlight': <Object?>[],
          'status': 'provisional',
          'source': 'synthetic, test only',
        },
      ],
      'cues': cues,
    };

    test('repeat and confirmation cues need their text (D34)', () {
      expect(
        () => ExerciseDefinition.fromJson(
          withRule(exerciseJson(), repeatCue: 'c2'),
        ),
        throwsFormatException,
      );
      expect(
        () => ExerciseDefinition.fromJson(
          withRule(exerciseJson(), confirmCue: 'ok'),
        ),
        throwsFormatException,
      );
      final e = ExerciseDefinition.fromJson(
        withRule(
          exerciseJson(),
          repeatCue: 'c2',
          confirmCue: 'ok',
          cues: const {'c': 'C.', 'c2': 'C again.', 'ok': 'OK.'},
        ),
      );
      expect(e.rules.single.cueIds, {'c', 'c2', 'ok'});
    });

    test('an enabled rule needs a cool-down in a hold, not in reps (D34)', () {
      Map<String, Object?> hold() => {
        ...exerciseJson(),
        'movement': {
          'type': 'hold',
          'driver': {
            'type': 'jointAngle',
            'points': ['hip', 'knee', 'ankle'],
            'side': 'left',
          },
          'inPositionWhen': 'lessThan',
          'level': 120,
          'status': 'provisional',
          'source': 'test',
        },
      };
      expect(
        () => ExerciseDefinition.fromJson(withRule(hold())),
        throwsFormatException,
      );
      expect(
        () => ExerciseDefinition.fromJson(withRule(hold(), coolDownMs: 1000)),
        returnsNormally,
      );
      expect(
        () => ExerciseDefinition.fromJson(withRule(exerciseJson())),
        returnsNormally,
      );
    });

    test('id must be snake_case', () {
      expect(
        () => ExerciseDefinition.fromJson(exerciseJson(id: 'Wall Slide')),
        throwsFormatException,
      );
    });
  });

  group('ExerciseTable.load', () {
    Future<ExerciseTable> load(
      Map<String, Object?> index,
      Map<String, Object?> files,
    ) => ExerciseTable.load(
      jsonEncode(index),
      (name) async => jsonEncode(files[name]),
    );

    test('rejects an id that does not match its file name', () {
      expect(
        load(
          {
            'ruleTableVersion': '1',
            'exercises': ['other.json'],
          },
          {'other.json': exerciseJson()},
        ),
        throwsFormatException,
      );
    });

    test('rejects a duplicate, a missing version and bad JSON', () {
      expect(
        load(
          {
            'ruleTableVersion': '1',
            'exercises': ['demo.json', 'demo.json'],
          },
          {'demo.json': exerciseJson()},
        ),
        throwsFormatException,
      );
      expect(
        load(
          {
            'exercises': ['demo.json'],
          },
          {'demo.json': exerciseJson()},
        ),
        throwsFormatException,
      );
      expect(ExerciseTable.load('{', (_) async => ''), throwsFormatException);
    });

    test('names the failing file', () {
      expect(
        load(
          {
            'ruleTableVersion': '1',
            'exercises': ['demo.json'],
          },
          {
            'demo.json': {...exerciseJson(), 'movement': <String, Object?>{}},
          },
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            startsWith('demo.json:'),
          ),
        ),
      );
    });
  });
}
