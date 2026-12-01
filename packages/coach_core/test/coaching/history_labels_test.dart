import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'shipped_exercises.dart';

/// The history label for each flagged rep (HE-1). Labels are content data
/// (RE-3), so the shipped files are checked here, not in Dart.
void main() {
  group('history labels (HE-1, RE-3)', () {
    test(
      'every shipped form rule, enabled or not, has a history label',
      () async {
        final table = await loadShipped();
        for (final e in table.exercises.values) {
          for (final r in e.rules) {
            expect(
              e.historyLabels.containsKey(r.id),
              isTrue,
              reason: '${e.id}.${r.id} has no historyLabel',
            );
          }
        }
      },
    );

    test('a known rule gives its label; an unknown rule or exercise gives '
        'the fallback, never the id', () async {
      final table = await loadShipped();
      expect(
        table.historyLabelFor('wall_slide', 'uneven_elbow_height'),
        'Elbows uneven',
      );
      expect(
        table.historyLabelFor('split_squat', 'partial_depth'),
        'Shallow rep',
      );
      expect(
        table.historyLabelFor('wall_slide', 'trunk_lean'),
        fallbackHistoryLabel,
      );
      expect(table.historyLabelFor('wall_slide', 'elbow_drop'), 'Form cue');
      expect(
        table.historyLabelFor('no_such_exercise', 'partial_depth'),
        'Form cue',
      );
    });

    test('a label for a rule the exercise does not have is rejected', () async {
      final json = _shippedJson('wall_slide');
      (json['historyLabels'] as Map<String, Object?>)['no_such_rule'] = 'Oops';
      expect(
        () => ExerciseDefinition.fromJson(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('an empty or non-text label is rejected', () async {
      final empty = _shippedJson('wall_slide');
      (empty['historyLabels'] as Map<String, Object?>)['partial_range'] = '';
      expect(
        () => ExerciseDefinition.fromJson(empty),
        throwsA(isA<FormatException>()),
      );
      final notText = _shippedJson('wall_slide');
      (notText['historyLabels'] as Map<String, Object?>)['partial_range'] = 3;
      expect(
        () => ExerciseDefinition.fromJson(notText),
        throwsA(isA<FormatException>()),
      );
    });

    test('an exercise without historyLabels still parses (labels are '
        'optional in the data)', () {
      final json = _shippedJson('wall_slide')..remove('historyLabels');
      expect(ExerciseDefinition.fromJson(json).historyLabels, isEmpty);
    });
  });
}

Map<String, Object?> _shippedJson(String id) =>
    jsonDecode(File('$assetDir/$id.json').readAsStringSync())
        as Map<String, Object?>;
