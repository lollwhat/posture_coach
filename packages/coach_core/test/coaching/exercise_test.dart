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
        expect(e.movement.source, contains('Increment 1 baseline'));
      }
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
