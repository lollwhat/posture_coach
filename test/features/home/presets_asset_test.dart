import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/home/presets_provider.dart';

import '../../support/test_content.dart';

/// The shipped preset file, `assets/routines/presets.json` (R4, RO-3),
/// parsed by the app's own parser against the shipped content.
void main() {
  late PresetCatalogue catalogue;
  late HomeContent content;
  late Map<String, Object?> json;

  setUpAll(() async {
    final source = File(presetsPath).readAsStringSync();
    json = jsonDecode(source) as Map<String, Object?>;
    catalogue = PresetCatalogue.parse(source);
    content = await loadHomeContent(testAssetReader());
  });

  test('is provisional, not a placeholder, so release builds show it', () {
    expect(catalogue.status, ContentStatus.provisional);
    expect(catalogue.isPlaceholder, isFalse);
  });

  test('Upper body, Lower body and Full routine, in that order, all '
      'offered with the shipped exercises', () {
    expect(
      [for (final p in catalogue.presets) p.id],
      ['upper_body', 'lower_body', 'full_routine'],
    );
    expect(
      [for (final p in catalogue.presets) p.routine.name],
      ['Upper body', 'Lower body', 'Full routine'],
    );
    // None is left out (PresetCatalogue.available).
    expect(catalogue.available(content), hasLength(3));
    for (final p in catalogue.presets) {
      expect(p.routine.isPreset, isTrue);
    }
  });

  test('the drafted doses (sprint spec R4, dosage-research 3.1, 3.2)', () {
    Map<String, Object?> dose(String preset, int step) => catalogue.presets
        .firstWhere((p) => p.id == preset)
        .routine
        .steps[step]
        .dose
        .toJson();
    List<String> ids(String preset) => [
      for (final s
          in catalogue.presets.firstWhere((p) => p.id == preset).routine.steps)
        s.exerciseId,
    ];
    expect(ids('upper_body'), ['wall_slide']);
    expect(dose('upper_body', 0), {'sets': 2, 'reps': 10, 'restSeconds': 30});
    expect(ids('lower_body'), ['split_squat']);
    expect(dose('lower_body', 0), {'sets': 1, 'reps': 10, 'restSeconds': 30});
    expect(ids('full_routine'), ['wall_slide', 'split_squat']);
    for (final i in [0, 1]) {
      expect(dose('full_routine', i), {
        'sets': 1,
        'reps': 10,
        'restSeconds': 30,
      });
    }
  });

  test('Full routine has every shipped exercise once, front-view ones '
      'first, then side-view ones, 1 set each', () {
    final full = catalogue.presets
        .firstWhere((p) => p.id == 'full_routine')
        .routine;
    final library = {
      for (final part in content.home.bodyParts) ...part.exerciseIds,
    };
    expect({for (final s in full.steps) s.exerciseId}, library);
    expect(full.steps, hasLength(library.length));
    final views = [
      for (final s in full.steps)
        content.exercises.exercises[s.exerciseId]!.cameraView,
    ];
    final firstSide = views.indexOf(CameraView.side);
    expect(
      views.skip(firstSide).every((v) => v == CameraView.side),
      isTrue,
      reason: 'front-view exercises come first',
    );
    expect(
      viewChanges(full, (id) => content.exercises.exercises[id]!.cameraView),
      hasLength(1),
    );
    expect(full.steps.every((s) => s.dose.sets == 1), isTrue);
  });

  test('every preset and the file name a source (R4)', () {
    expect(
      json['source'],
      isA<String>().having((s) => s.trim(), 'trimmed', isNotEmpty),
    );
    for (final p in json['presets']! as List<Object?>) {
      final source = (p! as Map<String, Object?>)['source'];
      expect(source, isA<String>(), reason: '$p');
      expect((source! as String).trim(), isNotEmpty);
      expect(source, contains('dosage-research.md'));
      expect(source, contains("D52's limits"));
    }
  });
}
