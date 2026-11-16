import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../fixtures/format_error.dart';
import 'rules_support.dart';

Programme programmeFor(ProgrammeRuleEngine engine, IntakeResponse response) =>
    switch (engine.generate(response)) {
      ProgrammeGenerated(:final programme) => programme,
      final other => fail('expected a programme, got $other'),
    };

/// Exercise id to sets, in programme order.
Map<String, int> setsOf(Programme p) => {
  for (final e in p.exercises) e.exerciseId: e.sets,
};

void main() {
  final engine = demoEngine();

  group('base programme and rules', () {
    test('one region gives its base programme in table order', () {
      final p = programmeFor(engine, demoResponse());
      expect(setsOf(p), {'a_core1': 3, 'a_core2': 3, 'a_stretch': 1});
      expect(
        p.exercises.map((e) => e.reason),
        everyElement('Because you said A.'),
      );
      expect(p.omittedForTime, isEmpty);
      expect(p.estimatedSeconds, 150);
    });

    test('two regions follow questionnaire order, not selection order', () {
      final p = programmeFor(engine, demoResponse(regions: {'b', 'a'}));
      expect(p.exercises.map((e) => e.exerciseId), [
        'a_core1',
        'a_core2',
        'a_stretch',
        'b_core',
      ]);
      expect(p, programmeFor(engine, demoResponse(regions: {'a', 'b'})));
    });

    test('addSets raises volume for the block and adds the reason', () {
      final p = programmeFor(engine, demoResponse(boost: 'yes'));
      expect(setsOf(p), {'a_core1': 4, 'a_core2': 4, 'a_stretch': 1});
      expect(p.exercises[0].reasons, [
        'Because you said A.',
        'Because you said boost.',
      ]);
      expect(
        p.exercises[0].reason,
        'Because you said A. Because you said boost.',
      );
      expect(p.exercises[2].reasons, ['Because you said A.']);
      expect(p.exercises[0].estimatedSeconds, 80);
    });

    test('addExercise appends the exercise with the rule reason', () {
      final p = programmeFor(engine, demoResponse(extra: 'yes'));
      expect(p.exercises.last.exerciseId, 'general_mobility');
      expect(p.exercises.last.region, isNull);
      expect(p.exercises.last.holdSeconds, 30);
      expect(p.exercises.last.reps, isNull);
      expect(p.exercises.last.reasons, ['Because you said extra.']);
    });

    test('addExercise skips an exercise of a region that is not selected', () {
      final table = demoTableJson();
      (((table['rules']! as List)[1] as Map)['then'] as List).add({
        'action': 'addExercise',
        'exercise': 'b_core',
      });
      final e = demoEngine(table: copyJson(table));
      final onlyA = programmeFor(e, demoResponse(extra: 'yes'));
      expect(
        onlyA.exercises.map((x) => x.exerciseId),
        isNot(contains('b_core')),
      );
    });

    test('addExercise of an exercise already there only adds the reason', () {
      final table = demoTableJson();
      (((table['rules']! as List)[1] as Map)['then'] as List).add({
        'action': 'addExercise',
        'exercise': 'a_core1',
      });
      final p = programmeFor(
        demoEngine(table: copyJson(table)),
        demoResponse(extra: 'yes'),
      );
      expect(p.exercises.where((x) => x.exerciseId == 'a_core1'), hasLength(1));
      expect(p.exercises.first.sets, 3);
      expect(p.exercises.first.reasons, [
        'Because you said A.',
        'Because you said extra.',
      ]);
    });

    test('an emphasis answer for an unselected region is ignored', () {
      final response = IntakeResponse(
        answeredAt: answeredAt,
        regions: {'b'},
        redFlagAnswers: allClear(engine.questionnaire),
        answers: {'time': 'long', 'extra': 'no', 'boost': 'yes'},
      );
      expect(setsOf(programmeFor(engine, response)), {'b_core': 2});
    });

    test('records the rule-table version and the stated time (RE-5, RE-4)', () {
      final p = programmeFor(engine, demoResponse(time: 'four'));
      expect(p.ruleTableVersion, 't-7');
      expect(p.sessionSeconds, 240);
    });
  });

  group('determinism (RE-1)', () {
    test('identical answers give an identical programme', () {
      for (final r in allClearedResponses(engine.questionnaire)) {
        final first = programmeFor(engine, r);
        final again = programmeFor(demoEngine(), r);
        expect(again, first);
        expect(again.hashCode, first.hashCode);
      }
    });

    test('the order answers were given in and the date do not matter', () {
      final a = demoResponse(regions: {'a', 'b'}, boost: 'yes', extra: 'yes');
      final b = IntakeResponse(
        answeredAt: DateTime.utc(2030),
        regions: {'b', 'a'},
        redFlagAnswers: {'rf3': false, 'rf2': false, 'rf1': false},
        answers: {'boost': 'yes', 'extra': 'yes', 'time': 'long'},
      );
      expect(programmeFor(engine, b), programmeFor(engine, a));
    });

    test('different answers give a different programme', () {
      expect(
        programmeFor(engine, demoResponse(boost: 'yes')),
        isNot(programmeFor(engine, demoResponse())),
      );
    });
  });

  group('session time (RE-4)', () {
    // Region a with both rules: 80 + 80 + 30 + 30 = 220 s untrimmed.
    Programme at(String time) => programmeFor(
      engine,
      demoResponse(boost: 'yes', extra: 'yes', time: time),
    );

    test('nothing is trimmed when it fits', () {
      final p = at('four');
      expect(p.estimatedSeconds, 220);
      expect(p.omittedForTime, isEmpty);
    });

    test('first, sets added by rules are taken back with their reason', () {
      final p = at('three');
      expect(setsOf(p), {
        'a_core1': 3,
        'a_core2': 3,
        'a_stretch': 1,
        'general_mobility': 1,
      });
      expect(p.exercises[0].reasons, ['Because you said A.']);
      expect(p.estimatedSeconds, 180);
      expect(p.omittedForTime, isEmpty);
    });

    test('then mobility and stretching exercises are left out', () {
      final p = at('two');
      expect(setsOf(p), {'a_core1': 3, 'a_core2': 3});
      expect(p.omittedForTime, ['general_mobility', 'a_stretch']);
      expect(p.estimatedSeconds, 120);
    });

    test('then sets are cut one at a time from the last exercise', () {
      final p = at('one');
      expect(setsOf(p), {'a_core1': 2, 'a_core2': 1});
      expect(p.estimatedSeconds, 60);
    });

    test('last, strengthening exercises are left out, but the first exercise '
        'of each region stays', () {
      final p = programmeFor(
        engine,
        demoResponse(regions: {'a', 'b'}, time: 'one'),
      );
      expect(setsOf(p), {'a_core1': 1, 'b_core': 1});
      expect(p.omittedForTime, ['a_stretch', 'a_core2']);
      expect(p.estimatedSeconds, 50);
    });

    test('duration never exceeds the stated time, and every exercise has a '
        'reason (RE-2), for every possible intake', () {
      for (final r in allClearedResponses(engine.questionnaire)) {
        final p = programmeFor(engine, r);
        expect(p.estimatedSeconds, lessThanOrEqualTo(p.sessionSeconds));
        expect(p.exercises, isNotEmpty);
        for (final e in p.exercises) {
          expect(e.reason.trim(), isNotEmpty);
          expect(e.sets, greaterThanOrEqualTo(1));
        }
      }
    });

    test('a table whose smallest programme cannot fit the shortest session '
        'is rejected', () {
      final table = demoTableJson();
      (((table['exercises']! as List).first as Map)['dosage'] as Map)['reps'] =
          40;
      expect(
        () => demoEngine(table: copyJson(table)),
        throwsA(formatError('does not fit')),
      );
    });
  });

  group('incomplete or invalid intake', () {
    IntakeResponse response(Set<String> regions, Map<String, String> answers) =>
        IntakeResponse(
          answeredAt: answeredAt,
          regions: regions,
          redFlagAnswers: allClear(engine.questionnaire),
          answers: answers,
        );

    test('missing answers give no programme and are listed in order', () {
      final result = engine.generate(response({'a'}, {'extra': 'no'}));
      expect(result, isA<IntakeIncomplete>());
      expect((result as IntakeIncomplete).unansweredQuestionIds, [
        'time',
        'boost',
      ]);
    });

    test('unknown regions, questions and options are rejected', () {
      const full = {'time': 'long', 'extra': 'no', 'boost': 'no'};
      expect(
        () => engine.generate(response({'knees'}, full)),
        throwsArgumentError,
      );
      expect(
        () => engine.generate(response({'a'}, {...full, 'other': 'yes'})),
        throwsArgumentError,
      );
      expect(
        () => engine.generate(response({'a'}, {...full, 'extra': 'maybe'})),
        throwsArgumentError,
      );
      expect(
        () => engine.generate(
          IntakeResponse(
            answeredAt: answeredAt,
            regions: {'a'},
            redFlagAnswers: {...allClear(engine.questionnaire), 'rf9': false},
            answers: full,
          ),
        ),
        throwsArgumentError,
      );
    });

    test('a programme exercise cannot be made without a reason (RE-2)', () {
      ProgrammeExercise make(List<String> reasons) => ProgrammeExercise(
        exerciseId: 'x',
        name: 'X',
        block: ExerciseBlock.strengthening,
        sets: 1,
        reps: 1,
        reasons: reasons,
        estimatedSeconds: 1,
      );
      expect(() => make([]), throwsArgumentError);
      expect(() => make(['Because you said A.', ' ']), throwsArgumentError);
    });
  });

  group('rule table and questionnaire must fit together', () {
    void expectRejected(
      void Function(Map<String, Object?> table) edit,
      String message,
    ) {
      final table = demoTableJson();
      edit(table);
      expect(
        () => demoEngine(table: copyJson(table)),
        throwsA(formatError(message)),
      );
    }

    Map rule(Map<String, Object?> table, int i) =>
        (table['rules']! as List)[i] as Map;

    test('every emphasis question needs a rule (IQ-4)', () {
      expectRejected((t) => (t['rules']! as List).removeAt(0), 'IQ-4');
    });

    test('every region needs a base programme, and only known regions', () {
      expectRejected(
        (t) => (t['basePrograms']! as Map).remove('b'),
        'no base programme',
      );
      final questionnaire = demoQuestionnaireJson();
      (questionnaire['regions']! as List).removeLast();
      expect(
        () => demoEngine(questionnaire: copyJson(questionnaire)),
        throwsFormatException,
      );
    });

    test('rules must read known questions and options', () {
      expectRejected(
        (t) => (rule(t, 1)['when'] as Map)['question'] = 'nope',
        'unknown question',
      );
      expectRejected(
        (t) => (rule(t, 1)['when'] as Map)['anyOf'] = ['maybe'],
        'unknown option',
      );
    });

    test('actions must name known exercises, regions and kinds', () {
      expectRejected(
        (t) => ((rule(t, 1)['then'] as List).first as Map)['exercise'] = 'nope',
        'unknown "nope"',
      );
      expectRejected(
        (t) => ((rule(t, 0)['then'] as List).first as Map)['region'] = 'knees',
        'unknown "knees"',
      );
      expectRejected(
        (t) => ((rule(t, 0)['then'] as List).first as Map)['action'] = 'swap',
        'Unknown rule action',
      );
    });
  });
}
