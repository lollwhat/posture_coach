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
            final advice = result as ProfessionalAdvice;
            final question = questionnaire.redFlagQuestion(id)!;
            expect(advice.redFlagQuestionIds, [id]);
            expect(advice.level, question.level);
            expect(
              advice.advice,
              same(
                question.advice ?? questionnaire.redFlagAdvice[question.level],
              ),
            );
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
              case ProfessionalAdvice(:final redFlagQuestionIds, :final level):
                // A "yes" wins even when other questions are unanswered.
                expect(redFlagQuestionIds, yes);
                expect(yes, isNotEmpty);
                // The most urgent level answered "yes" (D27).
                final yesLevels = [
                  for (final id in yes)
                    questionnaire.redFlagQuestion(id)!.level.index,
                ];
                expect(level.index, yesLevels.reduce((a, b) => a < b ? a : b));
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

  group('red-flag levels (D27)', () {
    final engine = demoEngine();
    final q = engine.questionnaire;

    ProfessionalAdvice adviceFor(
      Map<String, bool> flags, [
      ProgrammeRuleEngine? e,
    ]) =>
        (e ?? engine).generate(demoResponse(redFlags: flags))
            as ProfessionalAdvice;

    test('the demo data has one question of each level, urgent first', () {
      expect([
        for (final rf in q.redFlagQuestions) rf.level,
      ], RedFlagLevel.values);
    });

    test('the most urgent "yes" decides the level, wherever it is', () {
      expect(
        adviceFor({'rf1': true, 'rf2': true, 'rf3': true}).level,
        RedFlagLevel.urgent,
      );
      expect(
        adviceFor({'rf2': true, 'rf3': true}).level,
        RedFlagLevel.checkFirst,
      );
      expect(
        adviceFor({'rf1': false, 'rf3': true}).level,
        RedFlagLevel.outOfScope,
      );
      expect(
        adviceFor({'rf1': true, 'rf3': true}).advice.title,
        'Advice urgent',
      );
      // A less urgent "yes" listed after an urgent one still loses to it.
      expect(adviceFor({'rf3': true, 'rf1': true}).level, RedFlagLevel.urgent);
    });

    test('a "yes" to an urgent question wins with the rest unanswered', () {
      final advice = adviceFor({'rf1': true});
      expect(advice.level, RedFlagLevel.urgent);
      expect(advice.redFlagQuestionIds, ['rf1']);
      expect(advice.advice, same(q.redFlagAdvice[RedFlagLevel.urgent]));
    });

    test("a question's own advice replaces its level's advice, never a more "
        "urgent level's", () {
      final json = demoQuestionnaireJson();
      final rf2 = (json['redFlagQuestions']! as List)[1] as Map;
      rf2['advice'] = {
        'title': 'Own advice',
        'body': ['As the source says.'],
      };
      final withOwn = demoEngine(questionnaire: json);
      final own = adviceFor({'rf2': true}, withOwn).advice;
      expect(own.title, 'Own advice');
      expect(own.body, ['As the source says.']);
      // It shares the question's status and source.
      expect(own.status, ContentStatus.reviewed);
      expect(own.source, 't');
      expect(
        adviceFor({'rf2': true, 'rf3': true}, withOwn).advice.title,
        'Own advice',
      );
      expect(
        adviceFor({'rf1': true, 'rf2': true}, withOwn).advice.title,
        'Advice urgent',
      );
    });

    test('of two "yes" answers at the same level, the first one\'s own '
        'advice is shown', () {
      final json = demoQuestionnaireJson();
      final questions = json['redFlagQuestions']! as List;
      // After rf2, so the levels stay most urgent first.
      questions.insert(2, {
        'id': 'rf4',
        'text': 'Test question',
        'status': 'reviewed',
        'source': 't',
        'level': 'checkFirst',
        'advice': {
          'title': 'Own advice of rf4',
          'body': ['x'],
        },
      });
      final e = demoEngine(questionnaire: json);
      expect(
        adviceFor({'rf2': true, 'rf4': true}, e).advice.title,
        'Advice checkFirst',
      );
      expect(
        adviceFor({'rf2': false, 'rf4': true}, e).advice.title,
        'Own advice of rf4',
      );
    });

    test('a "yes" at any level still gives no programme (NF-7)', () {
      for (final level in RedFlagLevel.values) {
        final id = q.redFlagQuestions.firstWhere((rf) => rf.level == level).id;
        final result = engine.generate(
          demoResponse(redFlags: {...allClear(q), id: true}),
        );
        expect(result, isNot(isA<ProgrammeGenerated>()), reason: level.name);
        expect(result, isA<ProfessionalAdvice>(), reason: level.name);
      }
    });
  });

  test('a rule cannot read a red-flag answer', () {
    final table = demoTableJson();
    ((table['rules']! as List).first as Map)['when'] = {
      'question': 'rf1',
      'anyOf': ['yes'],
    };
    expect(() => demoEngine(table: copyJson(table)), throwsFormatException);
  });
}
