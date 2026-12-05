import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';
import '../rules/rules_support.dart';

/// The home catalogue (D40, D43(b)) and how it fits the programme catalogue
/// and the exercise files (D16, D19, D42).
void main() {
  Map<String, Object?> shippedHomeJson() =>
      jsonDecode(File('$programmeAssetDir/home.json').readAsStringSync())
          as Map<String, Object?>;

  Map<String, Object?> part(Map<String, Object?> home, int i) =>
      (home['bodyParts'] as List)[i] as Map<String, Object?>;

  Future<HomeContent> contentFor(Map<String, Object?> home) async =>
      HomeContent(
        home: HomeCatalogue.fromJson(home),
        catalogue: ProgrammeRuleTable.parse(shippedRuleTableSource()),
        exercises: await loadShipped(),
      );

  group('shipped home catalogue', () {
    test('lists the two body parts in order with their exercises (D43(b))', () {
      final home = HomeCatalogue.parse(
        File('$programmeAssetDir/home.json').readAsStringSync(),
      );
      expect(
        [for (final p in home.bodyParts) p.label],
        ['Shoulders and upper back', 'Hips and legs'],
      );
      expect(
        [for (final p in home.bodyParts) p.exerciseIds],
        [
          ['wall_slide'],
          ['split_squat'],
        ],
      );
    });

    test('fits the programme catalogue and the exercise files, and is not '
        'placeholder, so a release build can show it (D19)', () async {
      final content = await contentFor(shippedHomeJson());
      expect(content.isPlaceholder, isFalse);
      expect(content.home.status, ContentStatus.provisional);
    });

    test('every catalogue exercise is on the home screen', () async {
      final content = await contentFor(shippedHomeJson());
      final onHome = {for (final p in content.home.bodyParts) ...p.exerciseIds};
      expect(onHome, content.catalogue.exercises.keys.toSet());
    });
  });

  group('home catalogue errors', () {
    test('an unknown exercise id is rejected', () async {
      final home = shippedHomeJson();
      part(home, 0)['exercises'] = ['wall_slide', 'push_up_plus'];
      expect(() => contentFor(home), throwsA(isA<FormatException>()));
    });

    test('an exercise with a coaching file but missing from the programme '
        'catalogue is rejected', () async {
      final rules =
          jsonDecode(shippedRuleTableSource()) as Map<String, Object?>;
      (rules['exercises']! as List).removeWhere(
        (e) => (e as Map<String, Object?>)['id'] == 'split_squat',
      );
      (rules['basePrograms']! as Map<String, Object?>).remove('hips');
      final catalogue = ProgrammeRuleTable.fromJson(rules);
      final exercises = await loadShipped();
      expect(exercises.exercises, contains('split_squat'));
      expect(
        () => HomeContent(
          home: HomeCatalogue.fromJson(shippedHomeJson()),
          catalogue: catalogue,
          exercises: exercises,
        ),
        throwsFormatException,
      );
    });

    test('an exercise in the catalogue without a coaching file is rejected '
        '(D16)', () async {
      final home = shippedHomeJson();
      final rules =
          jsonDecode(shippedRuleTableSource()) as Map<String, Object?>;
      final catalogue = rules['exercises'] as List;
      catalogue.add({
        ...(catalogue.first as Map<String, Object?>),
        'id': 'wall_angel',
        'name': 'Wall angel',
      });
      part(home, 0)['exercises'] = ['wall_slide', 'wall_angel'];
      // Built outside the closure, so only HomeContent can throw below.
      final homeCatalogue = HomeCatalogue.fromJson(home);
      final table = ProgrammeRuleTable.fromJson(rules);
      final exercises = await loadShipped();
      expect(
        () => HomeContent(
          home: homeCatalogue,
          catalogue: table,
          exercises: exercises,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('a body part with no exercises is rejected', () {
      final home = shippedHomeJson();
      part(home, 1)['exercises'] = <String>[];
      expect(() => HomeCatalogue.fromJson(home), throwsFormatException);
    });

    test('a missing or blank label is rejected', () {
      final missing = shippedHomeJson();
      part(missing, 0).remove('label');
      expect(() => HomeCatalogue.fromJson(missing), throwsFormatException);
      final blank = shippedHomeJson();
      part(blank, 0)['label'] = '  ';
      expect(() => HomeCatalogue.fromJson(blank), throwsFormatException);
    });

    test('no body parts, a repeated body part or an exercise on two cards '
        'is rejected', () {
      final none = shippedHomeJson()..['bodyParts'] = <Object>[];
      expect(() => HomeCatalogue.fromJson(none), throwsFormatException);

      final repeated = shippedHomeJson();
      part(repeated, 1)['id'] = part(repeated, 0)['id'];
      expect(() => HomeCatalogue.fromJson(repeated), throwsFormatException);

      final twice = shippedHomeJson();
      part(twice, 1)['exercises'] = ['split_squat', 'wall_slide'];
      expect(() => HomeCatalogue.fromJson(twice), throwsFormatException);
    });

    test('a missing version, status or source, or a non-snake_case id, is '
        'rejected', () {
      for (final key in ['version', 'status', 'source']) {
        final home = shippedHomeJson()..remove(key);
        expect(
          () => HomeCatalogue.fromJson(home),
          throwsFormatException,
          reason: key,
        );
      }
      final badId = shippedHomeJson();
      part(badId, 0)['id'] = 'Shoulders';
      expect(() => HomeCatalogue.fromJson(badId), throwsFormatException);
    });

    test('a home exercise without a learn note is rejected (D42)', () async {
      final wallSlide =
          jsonDecode(File('$assetDir/wall_slide.json').readAsStringSync())
                as Map<String, Object?>
            ..remove('learn');
      final exercises = await ExerciseTable.load(
        File('$assetDir/rule_table.json').readAsStringSync(),
        (name) async => name == 'wall_slide.json'
            ? jsonEncode(wallSlide)
            : File('$assetDir/$name').readAsString(),
      );
      expect(
        () => HomeContent(
          home: HomeCatalogue.fromJson(shippedHomeJson()),
          catalogue: ProgrammeRuleTable.parse(shippedRuleTableSource()),
          exercises: exercises,
        ),
        throwsFormatException,
      );
    });
  });

  group('learn notes on the home screen', () {
    Future<ExerciseTable> withChanged(
      String id,
      void Function(Map<String, Object?> json) change,
    ) {
      final json =
          jsonDecode(File('$assetDir/$id.json').readAsStringSync())
              as Map<String, Object?>;
      change(json);
      return ExerciseTable.load(
        File('$assetDir/rule_table.json').readAsStringSync(),
        (name) async => name == '$id.json'
            ? jsonEncode(json)
            : File('$assetDir/$name').readAsString(),
      );
    }

    test('a learn note naming a disabled rule is rejected, so a note never '
        'describes a check the app does not make', () async {
      // partial_range has no threshold; trunk_lean is not measurable from
      // the side.
      for (final (id, rule) in [
        ('wall_slide', 'partial_range'),
        ('split_squat', 'trunk_lean'),
      ]) {
        final exercises = await withChanged(id, (json) {
          ((json['learn']! as Map<String, Object?>)['mistakes']! as List).add({
            'rule': rule,
            'text': 'Something',
          });
        });
        expect(
          () => HomeContent(
            home: HomeCatalogue.fromJson(shippedHomeJson()),
            catalogue: ProgrammeRuleTable.parse(shippedRuleTableSource()),
            exercises: exercises,
          ),
          throwsFormatException,
          reason: rule,
        );
      }
    });

    test(
      'switching off a rule that a learn note names stops the load',
      () async {
        final exercises = await withChanged('split_squat', (json) {
          for (final r
              in (json['rules']! as List).cast<Map<String, Object?>>()) {
            if (r['id'] == 'partial_depth') r['threshold'] = null;
          }
        });
        expect(
          () => HomeContent(
            home: HomeCatalogue.fromJson(shippedHomeJson()),
            catalogue: ProgrammeRuleTable.parse(shippedRuleTableSource()),
            exercises: exercises,
          ),
          throwsFormatException,
        );
      },
    );
  });

  group('placeholder content (D19)', () {
    test('a placeholder home file, catalogue or learn note makes the content '
        'placeholder', () async {
      final home = shippedHomeJson()..['status'] = 'placeholder';
      expect((await contentFor(home)).isPlaceholder, isTrue);

      final rules = jsonDecode(shippedRuleTableSource()) as Map<String, Object?>
        ..['status'] = 'placeholder';
      expect(
        HomeContent(
          home: HomeCatalogue.fromJson(shippedHomeJson()),
          catalogue: ProgrammeRuleTable.fromJson(rules),
          exercises: await loadShipped(),
        ).isPlaceholder,
        isTrue,
      );

      final splitSquat =
          jsonDecode(File('$assetDir/split_squat.json').readAsStringSync())
              as Map<String, Object?>;
      (splitSquat['learn'] as Map<String, Object?>)['status'] = 'placeholder';
      final exercises = await ExerciseTable.load(
        File('$assetDir/rule_table.json').readAsStringSync(),
        (name) async => name == 'split_squat.json'
            ? jsonEncode(splitSquat)
            : File('$assetDir/$name').readAsString(),
      );
      expect(
        HomeContent(
          home: HomeCatalogue.fromJson(shippedHomeJson()),
          catalogue: ProgrammeRuleTable.parse(shippedRuleTableSource()),
          exercises: exercises,
        ).isPlaceholder,
        isTrue,
      );
    });
  });
}
