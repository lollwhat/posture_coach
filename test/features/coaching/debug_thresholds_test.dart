import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/debug_thresholds.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Guard: in a normal build, no rule without a sourced threshold can fire.
  // A rule with `threshold: null` stays disabled, and a rule whose source
  // still says `TODO(threshold)` must not have a threshold. Since 28 Nov
  // 2026 the enabled rules are wall_slide.uneven_elbow_height and
  // split_squat.partial_depth, and since 9 Dec 2026 also squat.partial_depth
  // and squat.trunk_lean (E1), because their sources name the developer
  // baseline and its date (D21, D26, D50).
  test('a normal build has no debug thresholds, and no rule without a '
      'sourced threshold can fire', () async {
    expect(kDebugThresholds, isEmpty);
    expect(kDebugThresholdsEnabled, isFalse);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final table = await container.read(exerciseTableProvider.future);
    expect(table.exercises.keys, containsAll(['wall_slide', 'split_squat']));
    final sourced = RegExp(
      r'baseline.*(\b\d{1,2} [A-Z][a-z]{2} 20\d\d\b|\b20\d\d-\d\d-\d\d\b)',
    );
    final enabled = <String>[];
    for (final e in table.exercises.values) {
      for (final r in e.rules) {
        final id = '${e.id}.${r.id}';
        if (r.threshold == null) {
          expect(r.enabled, isFalse, reason: id);
        }
        if (r.source.contains('TODO(threshold)')) {
          expect(r.threshold, isNull, reason: '$id has a TODO source');
          expect(r.enabled, isFalse, reason: id);
        }
        if (r.enabled) {
          expect(r.source, matches(sourced), reason: '$id: unsourced');
          enabled.add(id);
        }
      }
    }
    expect(enabled, [
      'wall_slide.uneven_elbow_height',
      'split_squat.partial_depth',
      'squat.partial_depth',
      'squat.trunk_lean',
    ]);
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
      // Only the named rule changes: the shipped uneven-elbow rule stays as
      // it was (enabled since 28 Nov 2026), nothing else is enabled.
      final shippedEnabled = ExerciseDefinition.fromJson(
        shipped,
      ).rules.where((r) => r.enabled).map((r) => r.id);
      expect(e.rules.where((r) => r.enabled).map((r) => r.id).toSet(), {
        ...shippedEnabled,
        'partial_range',
      });
      expect(shippedEnabled, ['uneven_elbow_height']);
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
