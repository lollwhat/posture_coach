import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/debug_thresholds.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a normal build has no debug thresholds, so no shipped rule can '
      'fire', () async {
    expect(kDebugThresholds, isEmpty);
    expect(kDebugThresholdsEnabled, isFalse);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final table = await container.read(exerciseTableProvider.future);
    expect(table.exercises.keys, containsAll(['wall_slide', 'split_squat']));
    for (final e in table.exercises.values) {
      for (final r in e.rules) {
        expect(r.enabled, isFalse, reason: '${e.id}.${r.id}');
      }
    }
  });

  test('parses exercise.rule=value pairs', () {
    expect(
      parseDebugThresholds(
        'wall_slide.partial_range=1.2, split_squat.partial_depth=100',
      ),
      {
        'wall_slide': {'partial_range': 1.2},
        'split_squat': {'partial_depth': 100.0},
      },
    );
    expect(parseDebugThresholds(''), isEmpty);
    for (final bad in ['wall_slide=1', 'a.b=x', 'a.b=', 'a.b=NaN']) {
      expect(() => parseDebugThresholds(bad), throwsFormatException);
    }
  });

  group('applyDebugThresholds', () {
    final shipped =
        jsonDecode(File('assets/exercises/wall_slide.json').readAsStringSync())
            as Map<String, Object?>;

    test('enables only the named rule and marks its source', () {
      final e = ExerciseDefinition.fromJson(
        applyDebugThresholds(shipped, {'partial_range': 1.2}),
      );
      final rule = e.rules.singleWhere((r) => r.id == 'partial_range');
      expect(rule.enabled, isTrue);
      expect(rule.threshold, 1.2);
      expect(rule.source, startsWith('DEBUG OVERRIDE'));
      expect(e.rules.where((r) => r.enabled), [rule]);
    });

    test('does not change the shipped data it was given', () {
      final before = jsonEncode(shipped);
      applyDebugThresholds(shipped, {'partial_range': 1.2});
      expect(jsonEncode(shipped), before);
    });

    test('an unknown rule is an error', () {
      expect(
        () => applyDebugThresholds(shipped, {'nope': 1}),
        throwsFormatException,
      );
    });
  });
}
