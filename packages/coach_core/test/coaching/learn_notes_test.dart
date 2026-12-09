import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'shipped_exercises.dart';

/// Learn notes (D42, HE-2): content data in each exercise file (RE-3).
void main() {
  Map<String, Object?> shippedJson(String id) =>
      jsonDecode(File('$assetDir/$id.json').readAsStringSync())
          as Map<String, Object?>;

  Map<String, Object?> learnOf(Map<String, Object?> json) =>
      json['learn']! as Map<String, Object?>;

  group('shipped learn notes', () {
    test(
      'every shipped exercise has a learn note with at least one body '
      'part worked, a mistake if any cue is enabled, provisional and sourced',
      () async {
        final table = await loadShipped();
        expect(
          table.exercises.keys,
          containsAll(['wall_slide', 'split_squat']),
        );
        for (final e in table.exercises.values) {
          final learn = e.learn;
          expect(learn, isNotNull, reason: e.id);
          expect(learn!.works, isNotEmpty, reason: e.id);
          for (final w in learn.works) {
            expect(w.trim(), isNotEmpty, reason: e.id);
          }
          // A note lists the mistakes its enabled cues watch for. An exercise
          // whose cues all failed their held-out run (squat, E1 step 5, 9 Dec
          // 2026) has none to list, and the Learn page hides the empty list;
          // this exception was agreed with the developer (9 Dec 2026).
          if (e.rules.any((r) => r.enabled)) {
            expect(learn.mistakes, isNotEmpty, reason: e.id);
          } else {
            expect(learn.mistakes, isEmpty, reason: e.id);
          }
          for (final m in learn.mistakes) {
            expect(m.text.trim(), isNotEmpty, reason: '${e.id}.${m.ruleId}');
          }
          expect(learn.status, ContentStatus.provisional, reason: e.id);
          expect(learn.source.trim(), isNotEmpty, reason: e.id);
        }
      },
    );

    test('each note keeps the stop advice for pain (D30)', () async {
      final table = await loadShipped();
      for (final e in table.exercises.values) {
        expect(
          e.learn!.stop,
          'If it causes pain, stop and speak to a health professional.',
          reason: e.id,
        );
      }
    });

    test('mistakes name exactly the enabled form rules, so a note never '
        'describes a check the app does not make', () async {
      final table = await loadShipped();
      for (final e in table.exercises.values) {
        expect(
          [for (final m in e.learn!.mistakes) m.ruleId],
          [
            for (final r in e.rules)
              if (r.enabled) r.id,
          ],
          reason: e.id,
        );
      }
    });
  });

  group('learn note errors', () {
    test('a mistake for an unknown rule is rejected', () {
      final json = shippedJson('wall_slide');
      (learnOf(json)['mistakes'] as List).add({
        'rule': 'no_such_rule',
        'text': 'Something',
      });
      expect(() => ExerciseDefinition.fromJson(json), throwsFormatException);
    });

    test('a repeated mistake rule is rejected', () {
      final json = shippedJson('wall_slide');
      final mistakes = learnOf(json)['mistakes'] as List;
      mistakes.add({...mistakes.first as Map<String, Object?>});
      expect(() => ExerciseDefinition.fromJson(json), throwsFormatException);
    });

    test('blank or missing works, mistake text, stop, status or source is '
        'rejected', () {
      for (final key in ['stop', 'source']) {
        final blank = shippedJson('split_squat');
        learnOf(blank)[key] = ' ';
        expect(
          () => ExerciseDefinition.fromJson(blank),
          throwsFormatException,
          reason: 'blank $key',
        );
      }
      for (final key in ['works', 'mistakes', 'stop', 'status', 'source']) {
        final missing = shippedJson('split_squat');
        learnOf(missing).remove(key);
        expect(
          () => ExerciseDefinition.fromJson(missing),
          throwsFormatException,
          reason: 'missing $key',
        );
      }
      final blankText = shippedJson('split_squat');
      ((learnOf(blankText)['mistakes'] as List).first
              as Map<String, Object?>)['text'] =
          '';
      expect(
        () => ExerciseDefinition.fromJson(blankText),
        throwsFormatException,
      );
    });

    test('works must be a non-empty list of non-blank phrases', () {
      for (final works in <Object>[
        <String>[],
        ['Buttocks (glutes)', '  '],
        'Buttocks (glutes)',
        [3],
      ]) {
        final json = shippedJson('split_squat');
        learnOf(json)['works'] = works;
        expect(
          () => ExerciseDefinition.fromJson(json),
          throwsFormatException,
          reason: '$works',
        );
      }
    });

    test('learn must be a map; an exercise without one still parses', () {
      final notMap = shippedJson('wall_slide')..['learn'] = 'text';
      expect(() => ExerciseDefinition.fromJson(notMap), throwsFormatException);
      final none = shippedJson('wall_slide')..remove('learn');
      expect(ExerciseDefinition.fromJson(none).learn, isNull);
    });
  });
}
