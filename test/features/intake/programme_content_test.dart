import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/intake/programme_content.dart';

import '../../support/test_content.dart';

void main() {
  test('the shipped assets load, fit together, and only the exercises with '
      'coaching files can be offered (D16)', () async {
    final engine = await loadProgrammeEngine(testAssetReader());
    expect(engine.coachableExerciseIds, {'wall_slide', 'split_squat'});
    for (final id in engine.table.exercises.keys) {
      expect(
        engine.isCoachable(id),
        id == 'wall_slide' || id == 'split_squat',
        reason: id,
      );
    }
  });

  test('the gate passes reviewed content without a banner', () async {
    final engine = await loadProgrammeEngine(reviewedContent());
    expect(engine.usesPlaceholderContent, isFalse);
    for (final allow in [false, true]) {
      final gate = ContentGate.forEngine(engine, allowPlaceholder: allow);
      expect(gate, isA<ContentReady>());
      expect((gate as ContentReady).showPlaceholderBanner, isFalse);
    }
  });

  test('the shipped content passes the release gate with no banner (D19): '
      'a normal or profile build can run intake', () async {
    final engine = await loadProgrammeEngine(testAssetReader());
    expect(engine.usesPlaceholderContent, isFalse);
    final gate = ContentGate.forEngine(engine, allowPlaceholder: false);
    expect(gate, isA<ContentReady>());
    expect((gate as ContentReady).showPlaceholderBanner, isFalse);
  });

  test('the gate refuses placeholder content unless allowed (D19)', () async {
    // The gate is tested on a placeholder fixture, not the shipped files,
    // which are provisional (see the release-gate test above).
    final engine = await loadProgrammeEngine(
      testAssetReader({
        questionnairePath: jsonEncode(
          testQuestionnaireJson(status: 'placeholder'),
        ),
        rulesPath: jsonEncode(testRulesJson(status: 'placeholder')),
      }),
    );
    expect(engine.usesPlaceholderContent, isTrue);
    expect(
      ContentGate.forEngine(engine, allowPlaceholder: false),
      isA<ContentNotReady>(),
    );
    final debug = ContentGate.forEngine(engine, allowPlaceholder: true);
    expect(debug, isA<ContentReady>());
    expect((debug as ContentReady).showPlaceholderBanner, isTrue);
  });
}
