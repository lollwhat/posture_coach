import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../fixtures/format_error.dart';
import 'content_support.dart';

/// The exercise catalogue parser (RE-3, D19) and the shipped catalogue,
/// entry by entry.
void main() {
  ExerciseCatalogue parse(void Function(Map<String, Object?> json) edit) {
    final json = shippedCatalogueJson();
    edit(json);
    return ExerciseCatalogue.fromJson(json);
  }

  Map exercise(Map<String, Object?> json, int i) =>
      (json['exercises']! as List)[i] as Map;

  group('shipped catalogue', () {
    final catalogue = ExerciseCatalogue.parse(shippedCatalogueSource());

    test('ships only wall slide and split squat (D22, D26)', () {
      expect(catalogue.exercises.keys, ['wall_slide', 'split_squat']);
    });

    test('is provisional, not placeholder, so a release build can run it '
        '(D19)', () {
      expect(catalogue.status, ContentStatus.provisional);
      expect(catalogue.isPlaceholder, isFalse);
      expect(catalogue.timing.status, ContentStatus.provisional);
    });

    test('nothing is marked reviewed, and every entry names its source', () {
      for (final e in catalogue.exercises.values) {
        expect(e.status, ContentStatus.provisional, reason: e.id);
        expect(e.source, isNot(contains('TODO(content)')), reason: e.id);
        expect(e.source.trim(), isNotEmpty, reason: e.id);
      }
      expect(catalogue.timing.source, isNot(contains('TODO(content)')));
      expect(catalogue.timing.source, contains('Developer estimate'));
    });

    test('the dosage of each exercise cites the dosage research and D30 '
        '(dosage-research.md, RE-6)', () {
      for (final e in catalogue.exercises.values) {
        expect(e.source, contains('dosage-research'), reason: e.id);
        expect(e.source, contains('ACSM 2009'), reason: e.id);
        expect(e.source, contains('Garber et al. 2011'), reason: e.id);
        expect(e.source, contains('D30'), reason: e.id);
      }
    });

    test('wall slide is 10 reps; split squat is 10 reps on each leg', () {
      final wall = catalogue.exercises['wall_slide']!.dosage;
      final squat = catalogue.exercises['split_squat']!.dosage;
      expect([wall.reps, wall.holdSeconds, wall.perSide], [10, null, false]);
      expect([squat.reps, squat.holdSeconds, squat.perSide], [10, null, true]);
    });

    test('rest between sets is 30 s', () {
      expect(catalogue.timing.restSecondsBetweenSets, 30);
    });
  });

  group('parsing', () {
    test('the catalogue and its exercise map cannot be changed', () {
      final c = parse((_) {});
      expect(
        () => c.exercises['x'] = c.exercises['wall_slide']!,
        throwsUnsupportedError,
      );
    });

    test('placeholder status shows on the catalogue, whichever entry carries '
        'it', () {
      expect(parse((j) => j['status'] = 'placeholder').isPlaceholder, isTrue);
      expect(
        parse(
          (j) => (j['timing']! as Map)['status'] = 'placeholder',
        ).isPlaceholder,
        isTrue,
      );
      expect(
        parse((j) => exercise(j, 1)['status'] = 'placeholder').isPlaceholder,
        isTrue,
      );
    });

    test('version must not be empty', () {
      expect(
        () => parse((j) => j['catalogueVersion'] = ''),
        throwsA(formatError('version')),
      );
    });

    test('dosage needs reps or a hold, not both, and above zero', () {
      for (final dosage in [
        <String, Object?>{},
        {'reps': 8, 'holdSeconds': 20},
        {'reps': 0},
        {'holdSeconds': -5},
        {'reps': 2.5},
        {'reps': 8, 'perSide': 'yes'},
      ]) {
        expect(
          () => parse((j) => exercise(j, 0)['dosage'] = dosage),
          throwsFormatException,
          reason: '$dosage',
        );
      }
      expect(
        parse(
          (j) => exercise(j, 0)['dosage'] = {'holdSeconds': 30},
        ).exercises['wall_slide']!.dosage.holdSeconds,
        30,
      );
    });

    test('a repeated id is rejected', () {
      expect(
        () => parse((j) => exercise(j, 1)['id'] = 'wall_slide'),
        throwsA(formatError('repeats')),
      );
    });

    test('an id must be snake_case, and rest must not be negative', () {
      expect(
        () => parse((j) => exercise(j, 0)['id'] = 'Wall slide'),
        throwsFormatException,
      );
      expect(
        () =>
            parse((j) => (j['timing']! as Map)['restSecondsBetweenSets'] = -1),
        throwsFormatException,
      );
    });

    test('malformed files are rejected', () {
      expect(() => ExerciseCatalogue.parse('not json'), throwsFormatException);
      expect(() => parse((j) => j.remove('timing')), throwsFormatException);
      expect(() => parse((j) => j['status'] = 'done'), throwsFormatException);
      expect(
        () => parse((j) => exercise(j, 0).remove('name')),
        throwsFormatException,
      );
      expect(
        () => parse((j) => exercise(j, 0)['source'] = '  '),
        throwsFormatException,
      );
    });
  });
}
