import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'programme_rule_engine_test.dart' show programmeFor, setsOf;
import 'rules_support.dart';

/// D16: a programme only offers exercises that have coaching data.
void main() {
  ProgrammeRuleEngine engineWith(Set<String>? coachable) => ProgrammeRuleEngine(
    questionnaire: IntakeQuestionnaire.fromJson(demoQuestionnaireJson()),
    table: ProgrammeRuleTable.fromJson(demoTableJson()),
    coachableExerciseIds: coachable,
  );

  group('demo data', () {
    test('no restriction when the set is not given', () {
      final p = programmeFor(engineWith(null), demoResponse());
      expect(setsOf(p).keys, ['a_core1', 'a_core2', 'a_stretch']);
      expect(p.omittedWithoutCoaching, isEmpty);
    });

    test('a base exercise without coaching data is left out and listed', () {
      final p = programmeFor(
        engineWith({'a_core1', 'a_stretch', 'b_core', 'general_mobility'}),
        demoResponse(),
      );
      expect(setsOf(p).keys, ['a_core1', 'a_stretch']);
      expect(p.omittedWithoutCoaching, ['a_core2']);
      expect(p.omittedForTime, isEmpty);
    });

    test('a rule cannot add an exercise without coaching data', () {
      final engine = engineWith({'a_core1', 'a_core2', 'a_stretch', 'b_core'});
      final p = programmeFor(engine, demoResponse(extra: 'yes'));
      expect(setsOf(p).keys, isNot(contains('general_mobility')));
      expect(p.omittedWithoutCoaching, ['general_mobility']);
    });

    test('added sets only reach exercises that are offered', () {
      final p = programmeFor(
        engineWith({'a_core2', 'a_stretch'}),
        demoResponse(boost: 'yes'),
      );
      expect(setsOf(p), {'a_core2': 4, 'a_stretch': 1});
    });

    test('the first coachable base exercise is the one kept when time is '
        'short', () {
      // a_core1 cannot be coached, so a_core2 anchors region a.
      final p = programmeFor(
        engineWith({'a_core2', 'a_stretch', 'b_core'}),
        demoResponse(time: 'one'),
      );
      expect(setsOf(p).keys, ['a_core2']);
      expect(p.estimatedSeconds, lessThanOrEqualTo(p.sessionSeconds));
      expect(p.omittedWithoutCoaching, ['a_core1']);
    });

    test('a region with nothing coachable gives an empty programme, never '
        'an uncoachable exercise', () {
      final p = programmeFor(engineWith({'b_core'}), demoResponse());
      expect(p.exercises, isEmpty);
      expect(p.omittedWithoutCoaching, ['a_core1', 'a_core2', 'a_stretch']);
    });

    test('an empty set offers nothing', () {
      final p = programmeFor(engineWith({}), demoResponse(regions: {'a', 'b'}));
      expect(p.exercises, isEmpty);
    });

    test('ids outside the catalogue are ignored', () {
      final p = programmeFor(
        engineWith({'a_core1', 'not_in_catalogue'}),
        demoResponse(),
      );
      expect(setsOf(p).keys, ['a_core1']);
    });

    test('the red-flag gate is unchanged by the restriction (NF-7)', () {
      final engine = engineWith({'a_core1'});
      expect(
        engine.generate(
          demoResponse(redFlags: {'rf1': false, 'rf2': true, 'rf3': false}),
        ),
        isA<ProfessionalAdvice>(),
      );
      expect(
        engine.generate(demoResponse(redFlags: {'rf1': false})),
        isA<IntakeIncomplete>(),
      );
    });

    test('same answers and same set give an equal programme (RE-1)', () {
      final a = programmeFor(engineWith({'a_core1'}), demoResponse());
      final b = programmeFor(engineWith({'a_core1'}), demoResponse());
      final c = programmeFor(engineWith({'a_core2'}), demoResponse());
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });

    test('the set cannot be changed after the engine is built', () {
      final ids = {'a_core1'};
      final engine = engineWith(ids);
      ids.add('a_core2');
      expect(engine.isCoachable('a_core2'), isFalse);
      expect(() => engine.coachableExerciseIds!.add('x'), throwsA(anything));
    });
  });

  group('shipped content', () {
    test('with the shipped coaching data, every intake gets a programme with '
        'an exercise in each selected region (D16)', () {
      final engine = ProgrammeRuleEngine(
        questionnaire: IntakeQuestionnaire.parse(shippedQuestionnaireSource()),
        table: ProgrammeRuleTable.parse(shippedRuleTableSource()),
        coachableExerciseIds: {'wall_slide', 'split_squat'},
      );
      for (final response in allClearedResponses(engine.questionnaire)) {
        final p = programmeFor(engine, response);
        expect(p.exercises, isNotEmpty);
        expect(
          {for (final e in p.exercises) e.region},
          containsAll(response.regions),
          reason: '${response.regions} ${response.answers}',
        );
      }
    });

    test('the first base exercise of each region has coaching data', () {
      final table = ProgrammeRuleTable.parse(shippedRuleTableSource());
      for (final MapEntry(key: region, value: base)
          in table.basePrograms.entries) {
        expect(
          {'wall_slide', 'split_squat'},
          contains(base.first.exerciseId),
          reason: region,
        );
      }
    });

    final questionnaire = IntakeQuestionnaire.parse(
      shippedQuestionnaireSource(),
    );
    final table = ProgrammeRuleTable.parse(shippedRuleTableSource());

    test('every context and emphasis answer can change the sets of a '
        'coachable exercise; daily sitting time is gone (D28)', () {
      const coachable = {'wall_slide', 'split_squat'};
      final engine = ProgrammeRuleEngine(
        questionnaire: questionnaire,
        table: table,
        coachableExerciseIds: coachable,
      );
      expect(questionnaire.question('sitting_time'), isNull);
      expect(table.exercises.keys, isNot(contains('desk_break_placeholder')));
      final longest = questionnaire.sessionTimeQuestion.options.reduce(
        (a, b) => a.minutes! >= b.minutes! ? a : b,
      );
      final everyRegion = {for (final r in questionnaire.regions) r.id};
      final base = {
        for (final q in questionnaire.questionsFor(everyRegion))
          q.id: q.options.first.id,
        questionnaire.sessionTimeQuestion.id: longest.id,
      };
      Map<String, int> setsFor(Map<String, String> answers) => {
        for (final e in programmeFor(
          engine,
          IntakeResponse(
            answeredAt: answeredAt,
            regions: everyRegion,
            redFlagAnswers: allClear(questionnaire),
            answers: answers,
          ),
        ).exercises)
          e.exerciseId: e.sets,
      };
      for (final q in questionnaire.questions) {
        if (q.kind == QuestionKind.sessionTime) continue;
        final outcomes = {
          for (final o in q.options) setsFor({...base, q.id: o.id}).toString(),
        };
        expect(
          outcomes.length,
          greaterThan(1),
          reason: '${q.id}: no answer changes wall slide or split squat sets',
        );
      }
    });

    test('every programme for every answer only names coachable exercises, '
        'fits the session and gives reasons', () {
      for (final coachable in [
        {'wall_slide', 'split_squat'},
        {'split_squat'},
        <String>{},
      ]) {
        final engine = ProgrammeRuleEngine(
          questionnaire: questionnaire,
          table: table,
          coachableExerciseIds: coachable,
        );
        for (final response in allClearedResponses(questionnaire)) {
          final p = programmeFor(engine, response);
          for (final e in p.exercises) {
            expect(coachable, contains(e.exerciseId));
            expect(e.reason.trim(), isNotEmpty);
          }
          expect(p.estimatedSeconds, lessThanOrEqualTo(p.sessionSeconds));
          expect(p.omittedWithoutCoaching.where(coachable.contains), isEmpty);
        }
      }
    });

    test('with the exercises the app coaches, every programme starts at 1 '
        'set and fits its time at 2 sets, so the D30 offer can always be '
        'made (RE-4, RE-6)', () {
      final engine = ProgrammeRuleEngine(
        questionnaire: questionnaire,
        table: table,
        coachableExerciseIds: const {'wall_slide', 'split_squat'},
      );
      for (final response in allClearedResponses(questionnaire)) {
        final p = programmeFor(engine, response);
        expect(p.exercises.map((e) => e.sets), everyElement(1));
        final two = engine.withSetsPerExercise(p, SetProgression.maxSets);
        expect(two, isNotNull, reason: '${response.answers}');
        expect(two!.exercises.map((e) => e.sets), everyElement(2));
        expect(two.estimatedSeconds, lessThanOrEqualTo(p.sessionSeconds));
      }
    });
  });
}
