import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'rules_support.dart';

void main() {
  // IQ-2, NF-7, O5: every red-flag path, on the made-up data (three
  // questions) and on the shipped data.
  final engines = {'demo data': demoEngine(), 'shipped data': shippedEngine()};

  for (final MapEntry(key: name, value: engine) in engines.entries) {
    final questionnaire = engine.questionnaire;
    final redFlagIds = [for (final q in questionnaire.redFlagQuestions) q.id];
    final cleared = allClearedResponses(questionnaire);

    IntakeResponse withRedFlags(IntakeResponse r, Map<String, bool> flags) =>
        IntakeResponse(
          answeredAt: r.answeredAt,
          regions: r.regions,
          redFlagAnswers: flags,
          answers: r.answers,
        );

    group('red-flag gate on $name', () {
      test('all "no" answers pass', () {
        expect(redFlagIds, isNotEmpty);
        for (final r in cleared) {
          expect(screenRedFlags(questionnaire, r), isA<RedFlagsCleared>());
          expect(engine.generate(r), isA<ProgrammeGenerated>());
        }
      });

      for (final id in redFlagIds) {
        test('"yes" to $id alone gives professional advice, no programme', () {
          for (final r in cleared) {
            final result = engine.generate(
              withRedFlags(r, {...allClear(questionnaire), id: true}),
            );
            expect(result, isA<ProfessionalAdvice>());
            expect((result as ProfessionalAdvice).redFlagQuestionIds, [id]);
          }
        });

        test('leaving $id unanswered gives no programme', () {
          for (final r in cleared) {
            final result = engine.generate(
              withRedFlags(r, {...allClear(questionnaire)}..remove(id)),
            );
            expect(result, isA<IntakeIncomplete>());
            expect((result as IntakeIncomplete).unansweredQuestionIds, [id]);
          }
        });
      }

      test('every yes / no / unanswered combination except all "no" blocks '
          'the programme, for every set of other answers', () {
        final patterns = blockingRedFlagPatterns(questionnaire);
        // 3^n patterns minus the one that passes.
        var expected = 1;
        for (var i = 0; i < redFlagIds.length; i++) {
          expected *= 3;
        }
        expect(patterns, hasLength(expected - 1));

        for (final pattern in patterns) {
          final yes = [
            for (final id in redFlagIds)
              if (pattern[id] == true) id,
          ];
          final missing = [
            for (final id in redFlagIds)
              if (!pattern.containsKey(id)) id,
          ];
          for (final r in cleared) {
            final result = engine.generate(withRedFlags(r, pattern));
            expect(result, isNot(isA<ProgrammeGenerated>()));
            switch (result) {
              case ProfessionalAdvice(:final redFlagQuestionIds):
                // A "yes" wins even when other questions are unanswered.
                expect(redFlagQuestionIds, yes);
                expect(yes, isNotEmpty);
              case IntakeIncomplete(:final unansweredQuestionIds):
                expect(yes, isEmpty);
                expect(unansweredQuestionIds, missing);
              case ProgrammeGenerated():
                fail('programme generated for $pattern');
            }
          }
        }
      });

      test('no red-flag answers at all gives no programme', () {
        for (final r in cleared) {
          expect(engine.generate(withRedFlags(r, {})), isA<IntakeIncomplete>());
        }
      });

      test('a "yes" gives professional advice even if the rest of the intake '
          'is empty or invalid', () {
        final flagged = {...allClear(questionnaire), redFlagIds.first: true};
        for (final response in [
          IntakeResponse(
            answeredAt: answeredAt,
            regions: {questionnaire.regions.first.id},
            redFlagAnswers: flagged,
          ),
          IntakeResponse(
            answeredAt: answeredAt,
            regions: {'not_a_region'},
            redFlagAnswers: {...flagged, 'not_a_question': false},
            answers: {'nonsense': 'nonsense'},
          ),
        ]) {
          expect(engine.generate(response), isA<ProfessionalAdvice>());
        }
      });
    });
  }

  test('a rule cannot read a red-flag answer', () {
    final table = demoTableJson();
    ((table['rules']! as List).first as Map)['when'] = {
      'question': 'rf1',
      'anyOf': ['yes'],
    };
    expect(() => demoEngine(table: copyJson(table)), throwsFormatException);
  });
}
