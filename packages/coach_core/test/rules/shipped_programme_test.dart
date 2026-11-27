import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'programme_rule_engine_test.dart' show programmeFor;
import 'rules_support.dart';

/// O5: the shipped rule table and questionnaire, entry by entry. The content
/// is a placeholder for now; these tests hold for whatever replaces it.
void main() {
  final engine = shippedEngine();
  final questionnaire = engine.questionnaire;
  final table = engine.table;
  final responses = allClearedResponses(questionnaire);
  final programmes = [for (final r in responses) programmeFor(engine, r)];

  /// The longest session, so trimming does not hide a rule's effect.
  final longest = questionnaire.sessionTimeQuestion.options.reduce(
    (a, b) => a.minutes! >= b.minutes! ? a : b,
  );

  /// The first option of every question, with the longest session.
  IntakeResponse response(Set<String> regions, [Map<String, String>? edit]) =>
      IntakeResponse(
        answeredAt: answeredAt,
        regions: regions,
        redFlagAnswers: allClear(questionnaire),
        answers: {
          for (final q in questionnaire.questionsFor(regions))
            q.id: q.options.first.id,
          questionnaire.sessionTimeQuestion.id: longest.id,
          ...?edit,
        },
      );

  group('shipped content status', () {
    test('is provisional, not placeholder, so a release build can run it '
        '(D19, D21)', () {
      // Shipped content must never be placeholder: the release gate (D19)
      // would then stop intake. Reviewed is not reachable in v1 (D21).
      expect(questionnaire.status, ContentStatus.provisional);
      expect(table.status, ContentStatus.provisional);
      expect(questionnaire.isPlaceholder, isFalse);
      expect(table.isPlaceholder, isFalse);
      expect(engine.usesPlaceholderContent, isFalse);
    });

    test('no entry of the shipped files is placeholder', () {
      for (final q in questionnaire.questions) {
        expect(q.status, isNot(ContentStatus.placeholder), reason: q.id);
      }
      for (final e in table.exercises.values) {
        expect(e.status, isNot(ContentStatus.placeholder), reason: e.id);
      }
      expect(table.timing.status, isNot(ContentStatus.placeholder));
      // v1 ships no rules (D30), so the loop below checks nothing today.
      // This line makes that explicit; adding a rule must update it and
      // then the loop does real work.
      expect(table.rules, isEmpty, reason: 'v1 ships no emphasis rule (D30)');
      for (final r in table.rules) {
        expect(r.status, isNot(ContentStatus.placeholder), reason: r.id);
      }
    });

    test('the two red-flag questions are the developer-chosen C3 and C4, '
        'each sourced and provisional (IQ-2, D21)', () {
      expect(
        [for (final q in questionnaire.redFlagQuestions) q.id],
        ['rf_told_to_limit', 'rf_injury_or_operation'],
      );
      final told = questionnaire.redFlagQuestion('rf_told_to_limit')!;
      expect(told.level, RedFlagLevel.checkFirst);
      expect(told.text, endsWith('?'));
      expect(told.status, ContentStatus.provisional);
      expect(told.source, contains('PAR-Q+'));
      expect(told.source, contains('Get Active Questionnaire'));

      final injury = questionnaire.redFlagQuestion('rf_injury_or_operation')!;
      expect(injury.level, RedFlagLevel.outOfScope);
      expect(injury.text, endsWith('?'));
      expect(injury.status, ContentStatus.provisional);
      expect(injury.source, contains('Open Government Licence v3.0'));
      expect(injury.source, contains('docs/requirements.md section 2'));

      for (final q in questionnaire.redFlagQuestions) {
        expect(q.text, isNot(startsWith('PLACEHOLDER')), reason: q.id);
        expect(q.source, isNot(contains('TODO(content)')), reason: q.id);
        expect(q.id, isNot(startsWith('rf_placeholder')), reason: q.id);
      }
    });

    test(
      'no urgent red-flag question is included (developer choice); the '
      'levels present are checkFirst and outOfScope, in that order (D27)',
      () {
        expect(
          [for (final q in questionnaire.redFlagQuestions) q.level],
          [RedFlagLevel.checkFirst, RedFlagLevel.outOfScope],
        );
      },
    );

    test(
      'the urgent advice, kept because the loader needs advice for every '
      'level, gives Malaysia\'s emergency number and no placeholder text (D27)',
      () {
        final urgent = questionnaire.redFlagAdvice[RedFlagLevel.urgent]!;
        final text = [urgent.title, ...urgent.body].join(' ').toLowerCase();
        expect(text, contains('urgent or emergency medical care now'));
        expect(urgent.body.join(' '), contains('999'));
        expect(text, isNot(contains('placeholder')));
        expect(text, isNot(contains('todo')));
        expect(urgent.status, ContentStatus.provisional);
      },
    );

    test('nothing is marked reviewed, and every entry names its source', () {
      for (final e in table.exercises.values) {
        expect(e.status, isNot(ContentStatus.reviewed), reason: e.id);
        expect(e.status, ContentStatus.provisional, reason: e.id);
        expect(e.source, isNot(contains('TODO(content)')), reason: e.id);
        expect(e.source.trim(), isNotEmpty, reason: e.id);
      }
      for (final r in table.rules) {
        expect(r.status, isNot(ContentStatus.reviewed), reason: r.id);
        expect(r.source, isNot(contains('TODO(content)')), reason: r.id);
      }
      expect(table.timing.status, isNot(ContentStatus.reviewed));
      expect(table.timing.source, isNot(contains('TODO(content)')));
      expect(table.timing.source, contains('Developer estimate'));
    });

    test('the dosage of each exercise cites the dosage research and D30 '
        '(dosage-research.md, RE-6)', () {
      for (final id in ['wall_slide', 'split_squat']) {
        final source = table.exercises[id]!.source;
        expect(source, contains('dosage-research'), reason: id);
        expect(source, contains('ACSM 2009'), reason: id);
        expect(source, contains('Garber et al. 2011'), reason: id);
        expect(source, contains('D30'), reason: id);
      }
    });

    test('ships only wall slide and split squat (D22, D26): the four dropped '
        'exercises are gone from the catalogue and base programmes', () {
      const dropped = {
        'push_up_plus',
        'scapular_retraction',
        'glute_bridge',
        'hip_flexor_stretch',
      };
      expect(table.exercises.keys, {'wall_slide', 'split_squat'});
      for (final base in table.basePrograms.values) {
        for (final entry in base) {
          expect(dropped, isNot(contains(entry.exerciseId)));
        }
      }
    });

    test('wall slide and split squat are strengthening, one set of 10 to '
        'start (D30, RE-6)', () {
      final wall = table.exercises['wall_slide']!.dosage;
      final squat = table.exercises['split_squat']!.dosage;
      expect(table.exercises['wall_slide']!.block, ExerciseBlock.strengthening);
      expect(
        table.exercises['split_squat']!.block,
        ExerciseBlock.strengthening,
      );
      expect([wall.sets, wall.minSets, wall.reps], [1, 1, 10]);
      expect([squat.sets, squat.minSets, squat.reps], [1, 1, 10]);
      expect(squat.perSide, isTrue);
      expect(wall.perSide, isFalse);
    });

    test('regions are shoulders and hips (D2)', () {
      expect(questionnaire.regions.map((r) => r.id), ['shoulders', 'hips']);
    });
  });

  group('every rule-table entry (O5)', () {
    for (final MapEntry(key: region, value: base)
        in table.basePrograms.entries) {
      for (final entry in base) {
        test('base $region: ${entry.exerciseId} is in the programme with its '
            'reason', () {
          final p = programmeFor(engine, response({region}));
          final e = p.exercises.singleWhere(
            (e) => e.exerciseId == entry.exerciseId,
          );
          expect(e.reasons, contains(entry.reason));
          expect(
            e.sets,
            greaterThanOrEqualTo(table.exercises[e.exerciseId]!.dosage.sets),
          );
        });
      }
    }

    test('ships no emphasis rule (D30)', () {
      // D30 removed the only one (overhead stiffness added a wall slide
      // set; every exercise now starts at 1 set, RE-6). Restoring a rule
      // must change this test, so the loop below is not silently empty.
      expect(table.rules, isEmpty);
    });

    for (final rule in table.rules) {
      final question = questionnaire.question(rule.when.questionId)!;
      // Select every region so rules on any region can act.
      final regions = {for (final r in questionnaire.regions) r.id};
      final others = question.options.where(
        (o) => !rule.when.anyOf.contains(o.id),
      );

      test('rule ${rule.id} leaves an answer that does not fire it', () {
        expect(others, isNotEmpty);
      });
      if (others.isEmpty) continue;
      final off = others.first;

      for (final on in rule.when.anyOf) {
        test('rule ${rule.id} fires on "$on" and changes the programme', () {
          final without = programmeFor(
            engine,
            response(regions, {question.id: off.id}),
          );
          final withRule = programmeFor(
            engine,
            response(regions, {question.id: on}),
          );
          bool cites(ProgrammeExercise e) => e.reasons.contains(rule.reason);
          expect(without.exercises.where(cites), isEmpty);
          expect(withRule.exercises.where(cites), isNotEmpty);

          for (final action in rule.actions) {
            switch (action) {
              case AddExercise(:final exerciseId):
                expect(
                  withRule.exercises.map((e) => e.exerciseId),
                  contains(exerciseId),
                );
                expect(
                  without.exercises.map((e) => e.exerciseId),
                  isNot(contains(exerciseId)),
                );
              case AddSets(:final region, :final block, :final sets):
                final before = {
                  for (final e in without.exercises) e.exerciseId: e.sets,
                };
                final changed = withRule.exercises.where(
                  (e) => e.region == region && e.block == block,
                );
                expect(changed, isNotEmpty);
                for (final e in changed) {
                  expect(e.sets, before[e.exerciseId]! + sets);
                  expect(cites(e), isTrue);
                }
            }
          }
        });
      }
    }

    test('every exercise in the catalogue appears in some programme', () {
      final used = {
        for (final p in programmes)
          for (final e in p.exercises) e.exerciseId,
      };
      expect(used, table.exercises.keys.toSet());
    });

    test('every context and emphasis question is read by a rule '
        '(IQ-3, IQ-4)', () {
      for (final q in questionnaire.questions) {
        if (q.kind == QuestionKind.sessionTime) continue;
        expect(
          table.rules.where((r) => r.when.questionId == q.id),
          isNotEmpty,
          reason: q.id,
        );
      }
    });
  });

  group('every possible intake', () {
    test('every intake is checked: each region selection with every '
        'combination of its answers', () {
      // D28 removed questions, so the space is small; check it is all here.
      var expected = 0;
      for (final regions in regionSelections(questionnaire)) {
        var combos = 1;
        for (final q in questionnaire.questionsFor(regions)) {
          combos *= q.options.length;
        }
        expected += combos;
      }
      expect(responses.length, expected);
      // 9 since D30 removed the overhead-stiffness question (was 10).
      expect(responses.length, greaterThanOrEqualTo(9));
      for (final q in questionnaire.questions) {
        for (final o in q.options) {
          expect(
            responses.where((r) => r.answers[q.id] == o.id),
            isNotEmpty,
            reason: '${q.id}=${o.id}',
          );
        }
      }
      expect({for (final r in responses) r.regions.join(',')}, hasLength(3));
    });

    test('identical answers give an identical programme (RE-1)', () {
      final again = shippedEngine();
      for (final (i, r) in responses.indexed) {
        expect(programmeFor(again, r), programmes[i]);
        expect(programmeFor(engine, r), programmes[i]);
      }
    });

    test(
      'every exercise has a reason about what the user said (RE-2, NF-6)',
      () {
        for (final p in programmes) {
          expect(p.exercises, isNotEmpty);
          for (final e in p.exercises) {
            expect(e.reasons, isNotEmpty);
            for (final reason in e.reasons) {
              expect(
                reason,
                startsWith('Because you said '),
                reason: e.exerciseId,
              );
            }
          }
        }
      },
    );

    test('duration never exceeds the stated time (RE-4)', () {
      for (final (i, p) in programmes.indexed) {
        final r = responses[i];
        final minutes = questionnaire.sessionTimeQuestion
            .option(r.answers[questionnaire.sessionTimeQuestion.id]!)!
            .minutes!;
        expect(p.sessionSeconds, minutes * 60);
        expect(p.estimatedSeconds, lessThanOrEqualTo(minutes * 60));
      }
    });

    // D30 changed this expectation. The old test here was "the shortest
    // session trims something for some intake"; at 1 set per exercise the
    // shipped content needs no trimming for any intake. Trimming itself is
    // tested on synthetic tables in programme_rule_engine_test. This checks
    // RE-6 and RE-4 at the most sets (D30) instead.
    test('every new programme has 1 set per exercise (RE-6)', () {
      for (final p in programmes) {
        for (final e in p.exercises) {
          expect(e.sets, SetProgression.startingSets, reason: e.exerciseId);
        }
      }
    });

    test('at the most sets (D30) a programme is either within its time or '
        'not offered (RE-4)', () {
      final most = [
        for (final p in programmes)
          engine.withSetsPerExercise(p, SetProgression.maxSets),
      ];
      for (final (i, m) in most.indexed) {
        if (m == null) continue;
        expect(m.estimatedSeconds, lessThanOrEqualTo(m.sessionSeconds));
        expect(m.estimatedSeconds, greaterThan(programmes[i].estimatedSeconds));
        expect(m.exercises.every((e) => e.sets == 2), isTrue);
      }
      // With only wall slide and split squat at their shipped dose, every
      // programme fits at 2 sets (about 6 minutes at the longest), so the
      // null branch is not reached here. It is covered on a synthetic table
      // in set_progression_test (withSetsPerExercise returns null when the
      // programme would not fit).
      expect(most.whereType<Programme>(), isNotEmpty);
    });

    test('only selected regions and general exercises appear', () {
      for (final (i, p) in programmes.indexed) {
        for (final e in p.exercises) {
          expect(
            e.region == null || responses[i].regions.contains(e.region),
            isTrue,
          );
        }
      }
    });

    test('every programme records the rule-table version (RE-5)', () {
      for (final p in programmes) {
        expect(p.ruleTableVersion, table.version);
        expect(p.ruleTableVersion, isNotEmpty);
      }
    });
  });

  group('new content needs only data (RE-3)', () {
    Map<String, Object?> shippedTableJson() =>
        jsonDecode(shippedRuleTableSource()) as Map<String, Object?>;

    ProgrammeRuleEngine engineWith(Map<String, Object?> tableJson) =>
        ProgrammeRuleEngine(
          questionnaire: IntakeQuestionnaire.parse(
            shippedQuestionnaireSource(),
          ),
          table: ProgrammeRuleTable.parse(jsonEncode(tableJson)),
        );

    const newExercise = {
      'id': 'brand_new_exercise',
      'name': 'Brand new exercise',
      'region': 'hips',
      'block': 'strengthening',
      'dosage': {'sets': 1, 'minSets': 1, 'reps': 5},
      'status': 'provisional',
      'source': 'test',
    };

    test('an exercise added to the data appears in programmes', () {
      final json = shippedTableJson();
      (json['exercises']! as List).add(newExercise);
      ((json['basePrograms']! as Map)['hips'] as List).add({
        'exercise': 'brand_new_exercise',
        'reason': 'Because you said your hips are a concern.',
      });
      json['ruleTableVersion'] = '9.9.9';

      final p = programmeFor(engineWith(json), response({'hips'}));
      final added = p.exercises.singleWhere(
        (e) => e.exerciseId == 'brand_new_exercise',
      );
      expect(added.name, 'Brand new exercise');
      expect(added.sets, 1);
      expect(added.reps, 5);
      expect(added.reason, 'Because you said your hips are a concern.');
      expect(p.ruleTableVersion, '9.9.9');
      // The shipped table does not have it.
      expect(
        programmeFor(
          engine,
          response({'hips'}),
        ).exercises.map((e) => e.exerciseId),
        isNot(contains('brand_new_exercise')),
      );
    });

    test('a rule added to the data takes effect', () {
      final json = shippedTableJson();
      // The session-time question: D30 left no emphasis question.
      final question = questionnaire.sessionTimeQuestion;
      (json['exercises']! as List).add(newExercise);
      (json['rules']! as List).add({
        'id': 'brand_new_rule',
        'when': {
          'question': question.id,
          'anyOf': [question.options.last.id],
        },
        'then': [
          {'action': 'addExercise', 'exercise': 'brand_new_exercise'},
        ],
        'reason': 'Because you said something new.',
        'status': 'provisional',
        'source': 'test',
      });
      final changed = engineWith(json);

      final on = programmeFor(
        changed,
        response(
          {'shoulders', 'hips'},
          {question.id: question.options.last.id},
        ),
      );
      final off = programmeFor(
        changed,
        response(
          {'shoulders', 'hips'},
          {question.id: question.options.first.id},
        ),
      );
      expect(
        on.exercises
            .singleWhere((e) => e.exerciseId == 'brand_new_exercise')
            .reason,
        'Because you said something new.',
      );
      expect(
        off.exercises.map((e) => e.exerciseId),
        isNot(contains('brand_new_exercise')),
      );
    });
  });
}
