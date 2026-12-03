import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'programme_rule_engine_test.dart' show programmeFor;
import 'rules_support.dart';

SessionRecord _session({
  int id = 7,
  String programmeId = 'p1',
  bool finished = true,
  FeelRating? rating,
}) => SessionRecord(
  id: id,
  programmeId: programmeId,
  startedAt: DateTime.utc(2026, 11, 26, 9),
  completed: true,
  sets: const [],
  finishedAt: finished ? DateTime.utc(2026, 11, 26, 9, 10) : null,
  feelRating: rating,
);

int? _offer(SetLevel level, SessionRecord? last, {bool Function(int)? fits}) =>
    sessionSetsToOffer(
      programmeId: 'p1',
      level: level,
      lastSession: last,
      fits: fits,
    );

void main() {
  group('SetLevel', () {
    test('starts at 1 set with no answered offer (RE-6)', () {
      final level = SetLevel();
      expect(level.sets, 1);
      expect(level.offerAnsweredAfter, isNull);
      expect(SetProgression.startingSets, 1);
      expect(SetProgression.maxSets, 2);
    });

    test('rejects set counts outside 1 to 2 (v1 cap, D30)', () {
      expect(() => SetLevel(sets: 0), throwsArgumentError);
      expect(() => SetLevel(sets: 3), throwsArgumentError);
      expect(SetLevel(sets: 2).sets, 2);
    });
  });

  group('FeelRating', () {
    test('round-trips its stored name and rejects others', () {
      for (final r in FeelRating.values) {
        expect(FeelRating.fromName(r.name), r);
      }
      expect(() => FeelRating.fromName('fine'), throwsFormatException);
    });
  });

  group(
    'sessionSetsToOffer (old flow), every rating x current sets (RE-6)',
    () {
      final ratings = <FeelRating?>[...FeelRating.values, null];
      const expected = {
        // (rating, current sets) -> offered sets
        (FeelRating.tooEasy, 1): 2,
        (FeelRating.aboutRight, 1): 2,
        (FeelRating.tooHard, 1): null,
        (null, 1): null,
        // At the v1 cap nothing more is offered.
        (FeelRating.tooEasy, 2): null,
        (FeelRating.aboutRight, 2): null,
        (FeelRating.tooHard, 2): null,
        (null, 2): null,
      };
      for (final rating in ratings) {
        for (final sets in [1, 2]) {
          test('${rating?.name ?? 'no rating'} at $sets set(s) offers '
              '${expected[(rating, sets)] ?? 'nothing'}', () {
            expect(
              _offer(SetLevel(sets: sets), _session(rating: rating)),
              expected[(rating, sets)],
            );
          });
        }
      }
    },
  );

  group('sessionSetsToOffer (old flow), when no offer is made', () {
    final level = SetLevel();

    test('no session yet', () {
      expect(_offer(level, null), isNull);
    });

    test('the newest session is still open', () {
      expect(
        _offer(level, _session(finished: false, rating: FeelRating.tooEasy)),
        isNull,
      );
    });

    test("the newest session is another programme's", () {
      expect(
        _offer(
          level,
          _session(programmeId: 'old', rating: FeelRating.aboutRight),
        ),
        isNull,
      );
    });

    test('the user already answered the offer after that session', () {
      final last = _session(id: 7, rating: FeelRating.aboutRight);
      expect(_offer(SetLevel(offerAnsweredAfter: 7), last), isNull);
      // A later rated session offers again.
      expect(
        _offer(
          SetLevel(offerAnsweredAfter: 7),
          _session(id: 8, rating: FeelRating.aboutRight),
        ),
        2,
      );
    });

    test('2 sets would not fit the session time (RE-4)', () {
      final last = _session(rating: FeelRating.tooEasy);
      expect(_offer(level, last, fits: (_) => false), isNull);
      final asked = <int>[];
      expect(
        _offer(
          level,
          last,
          fits: (n) {
            asked.add(n);
            return true;
          },
        ),
        2,
      );
      expect(asked, [2]);
    });
  });

  group('sessionAnswerOffer (old flow)', () {
    test('accept raises to the offered sets and records the session', () {
      expect(
        sessionAnswerOffer(
          SetLevel(),
          sessionId: 7,
          offered: 2,
          accepted: true,
        ),
        SetLevel(sets: 2, offerAnsweredAfter: 7),
      );
    });

    test('decline keeps 1 set and records the session', () {
      final after = sessionAnswerOffer(
        SetLevel(),
        sessionId: 7,
        offered: 2,
        accepted: false,
      );
      expect(after, SetLevel(sets: 1, offerAnsweredAfter: 7));
      // The same offer is not made again.
      expect(_offer(after, _session(id: 7, rating: FeelRating.tooEasy)), null);
    });

    test('an offer above the cap or not one more is rejected', () {
      expect(
        () => sessionAnswerOffer(
          SetLevel(sets: 2),
          sessionId: 7,
          offered: 3,
          accepted: true,
        ),
        throwsArgumentError,
      );
      expect(
        () => sessionAnswerOffer(
          SetLevel(),
          sessionId: 7,
          offered: 1,
          accepted: true,
        ),
        throwsArgumentError,
      );
    });

    test('never goes past the cap, whatever is answered', () {
      var level = SetLevel();
      for (var id = 1; id <= 5; id++) {
        final offered = _offer(
          level,
          _session(id: id, rating: FeelRating.tooEasy),
        );
        if (offered == null) break;
        level = sessionAnswerOffer(
          level,
          sessionId: id,
          offered: offered,
          accepted: true,
        );
      }
      expect(level.sets, SetProgression.maxSets);
    });
  });

  group('ProgrammeRuleEngine.withSetsPerExercise', () {
    final engine = ProgrammeRuleEngine(
      questionnaire: IntakeQuestionnaire.parse(shippedQuestionnaireSource()),
      table: ProgrammeRuleTable.parse(shippedRuleTableSource()),
      coachableExerciseIds: const {'wall_slide', 'split_squat'},
    );
    final q = engine.questionnaire;
    IntakeResponse response(String timeOption) => IntakeResponse(
      answeredAt: answeredAt,
      regions: {for (final r in q.regions) r.id},
      redFlagAnswers: allClear(q),
      answers: {q.sessionTimeQuestion.id: timeOption},
    );
    final shortest = q.sessionTimeQuestion.options.reduce(
      (a, b) => a.minutes! <= b.minutes! ? a : b,
    );

    test('sets every exercise to 2 with times recomputed and a reason', () {
      final p = programmeFor(engine, response(shortest.id));
      final two = engine.withSetsPerExercise(p, 2, reason: 'Because two.')!;
      for (final (i, e) in two.exercises.indexed) {
        final before = p.exercises[i];
        expect(e.sets, 2);
        expect(e.reps, before.reps);
        expect(e.estimatedSeconds, greaterThan(before.estimatedSeconds));
        expect(e.reasons, [...before.reasons, 'Because two.']);
      }
      expect(two.sessionSeconds, p.sessionSeconds);
      expect(two.ruleTableVersion, p.ruleTableVersion);
    });

    test('at the same sets it changes nothing', () {
      final p = programmeFor(engine, response(shortest.id));
      expect(engine.withSetsPerExercise(p, 1, reason: 'Unused.'), p);
    });

    test('returns null when the session time would be exceeded (RE-4)', () {
      final p = programmeFor(engine, response(shortest.id));
      final tight = Programme(
        ruleTableVersion: p.ruleTableVersion,
        sessionSeconds: p.estimatedSeconds,
        exercises: p.exercises,
      );
      expect(engine.withSetsPerExercise(tight, 2), isNull);
    });
  });
}
