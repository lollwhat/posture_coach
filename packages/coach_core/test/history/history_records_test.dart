import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

ProgrammeExercise _exercise(String id, {int sets = 2, int? reps = 8}) =>
    ProgrammeExercise(
      exerciseId: id,
      name: 'Name of $id',
      block: ExerciseBlock.strengthening,
      region: id == 'general' ? null : 'shoulders',
      sets: sets,
      reps: reps,
      holdSeconds: reps == null ? 20 : null,
      perSide: reps == null,
      reasons: ['Because of answer A.', 'And answer B.'],
      estimatedSeconds: 90,
    );

CompletedSet _set(
  String id,
  DateTime at, {
  List<List<String>>? flags,
  Side? coachedSide,
  SelfReportedSide? selfReported,
}) => CompletedSet(
  coachedSide: coachedSide,
  selfReported: selfReported,
  exerciseId: id,
  exerciseName: 'Name of $id',
  startedAt: at,
  finishedAt: at.add(const Duration(minutes: 1)),
  isHold: false,
  held: Duration.zero,
  reps: [
    for (final (i, f) in (flags ?? [[], []]).indexed)
      RepResult(
        number: i + 1,
        completedAt: Duration(milliseconds: 1500 * (i + 1)),
        flaggedRules: f,
      ),
  ],
);

const _minute = Duration(minutes: 1);

/// Through a JSON string, as storage does.
Map<String, Object?> _viaText(Map<String, Object?> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, Object?>;

void main() {
  group('serialisation round trip', () {
    test('Programme keeps every field, including the rule-table version', () {
      final p = Programme(
        ruleTableVersion: 'rules-7',
        sessionSeconds: 600,
        exercises: [_exercise('wall_slide'), _exercise('general', reps: null)],
        omittedForTime: ['a'],
        omittedWithoutCoaching: ['b', 'c'],
      );
      final back = Programme.fromJson(_viaText(p.toJson()));
      expect(back, p);
      expect(back.ruleTableVersion, 'rules-7');
    });

    test('IntakeResponse keeps time, regions and both answer maps', () {
      final r = IntakeResponse(
        answeredAt: DateTime(2026, 11, 20, 9, 30, 1, 2, 3),
        regions: {'shoulders', 'hips'},
        redFlagAnswers: {'rf1': false, 'rf2': false},
        answers: {'time': 'long', 'hips_more': 'yes'},
      );
      final back = IntakeResponse.fromJson(_viaText(r.toJson()));
      expect(back.answeredAt, r.answeredAt);
      expect(back.regions, r.regions);
      expect(back.redFlagAnswers, r.redFlagAnswers);
      expect(back.answers, r.answers);
    });

    test('CompletedSet keeps each rep and its rule ids in order (FC-7)', () {
      final s = _set(
        'wall_slide',
        DateTime(2026, 11, 20, 10),
        flags: [
          [],
          ['trunk_lean', 'elbow_drop'],
          ['elbow_drop'],
        ],
      );
      final back = CompletedSet.fromJson(_viaText(s.toJson()));
      expect(back.toJson(), s.toJson());
      expect(back.reps[1].flaggedRules, ['trunk_lean', 'elbow_drop']);
      expect(back.summary.flaggedRepCount, 2);
    });

    test('the self-reported side round-trips apart from the measured reps '
        '(D29)', () {
      for (final done in [true, false]) {
        final s = _set(
          'split_squat',
          DateTime(2026, 11, 20, 10),
          flags: [
            ['knee_forward'],
            [],
          ],
          selfReported: SelfReportedSide(side: Side.right, done: done),
        );
        final back = CompletedSet.fromJson(_viaText(s.toJson()));
        expect(back.toJson(), s.toJson());
        expect(
          back.selfReported,
          SelfReportedSide(side: Side.right, done: done),
        );
        // The measured reps are the coached side's, unchanged.
        expect(back.reps, hasLength(2));
        expect(back.summary.flaggedRepCount, 1);
      }
      final pending = _set(
        'split_squat',
        DateTime(2026, 11, 20, 10),
        coachedSide: Side.left,
      );
      final pendingBack = CompletedSet.fromJson(_viaText(pending.toJson()));
      expect(pendingBack.coachedSide, Side.left);
      expect(pendingBack.selfReported, isNull);
      final reported = pending.withOtherSide(
        const SelfReportedSide(side: Side.right, done: true),
      );
      expect(
        CompletedSet.fromJson(_viaText(reported.toJson())).toJson(),
        reported.toJson(),
      );
      expect(reported.coachedSide, Side.left);
      expect(reported.reps, pending.reps);
      // The other side can't be the coached one.
      expect(
        () => pending.withOtherSide(
          const SelfReportedSide(side: Side.left, done: true),
        ),
        throwsArgumentError,
      );
      expect(
        () => CompletedSet.fromJson({...pending.toJson(), 'coachedSide': 'up'}),
        throwsFormatException,
      );
      final plain = _set('wall_slide', DateTime(2026, 11, 20, 10));
      expect(plain.toJson()['selfReported'], isNull);
      expect(plain.coachedSide, isNull);
      expect(
        CompletedSet.fromJson(_viaText(plain.toJson())).selfReported,
        isNull,
      );
    });

    test('malformed data is a FormatException, not a crash', () {
      expect(
        () => Programme.fromJson({'ruleTableVersion': 1}),
        throwsFormatException,
      );
      expect(
        () => CompletedSet.fromJson({'exerciseId': 'x'}),
        throwsFormatException,
      );
      final good = _set(
        'x',
        DateTime(2026, 11, 20),
        selfReported: const SelfReportedSide(side: Side.left, done: true),
      ).toJson();
      for (final bad in [
        'done',
        {'side': 'middle', 'done': true},
        {'side': 'left', 'done': 'yes'},
        {'side': 'left'},
      ]) {
        expect(
          () => CompletedSet.fromJson({...good, 'selfReported': bad}),
          throwsFormatException,
          reason: '$bad',
        );
      }
      expect(
        () => IntakeResponse.fromJson({
          'answeredAtUs': 0,
          'regions': ['a'],
          'redFlagAnswers': {'rf1': 'no'},
          'answers': <String, Object?>{},
        }),
        throwsFormatException,
      );
    });
  });

  test('CompletedSet rejects reps not numbered from 1', () {
    expect(
      () => CompletedSet(
        exerciseId: 'x',
        exerciseName: 'X',
        startedAt: DateTime(2026),
        finishedAt: DateTime(2026),
        isHold: false,
        held: Duration.zero,
        reps: [
          RepResult(number: 2, completedAt: Duration.zero, flaggedRules: []),
        ],
      ),
      throwsArgumentError,
    );
  });

  group('SessionRecord feel rating (D30)', () {
    final session = SessionRecord(
      id: 1,
      programmeId: 'p',
      startedAt: DateTime.utc(2026, 11, 26),
      completed: true,
      sets: const [],
    );

    test('is null until set, kept by copyWith, and in toJson', () {
      expect(session.feelRating, isNull);
      expect(session.toJson()['feelRating'], isNull);
      final rated = session.copyWith(feelRating: FeelRating.aboutRight);
      expect(rated.feelRating, FeelRating.aboutRight);
      expect(rated.toJson()['feelRating'], 'aboutRight');
      expect(
        rated.copyWith(completed: false).feelRating,
        FeelRating.aboutRight,
      );
    });
  });

  group('continuesSession', () {
    final day = DateTime(2026, 11, 20, 8);
    final session = SessionRecord(
      id: 1,
      programmeId: 'p1',
      startedAt: day,
      completed: false,
      sets: const [],
    );

    test('same programme, same day: continues', () {
      expect(
        continuesSession(
          session,
          programmeId: 'p1',
          at: DateTime(2026, 11, 20, 23, 59),
        ),
        isTrue,
      );
    });

    test('next day, other programme or no session: new session', () {
      expect(
        continuesSession(
          session,
          programmeId: 'p1',
          at: DateTime(2026, 11, 21),
        ),
        isFalse,
      );
      expect(continuesSession(session, programmeId: 'p2', at: day), isFalse);
      expect(continuesSession(null, programmeId: 'p1', at: day), isFalse);
    });

    test('a finished session takes no more sets, even the same day '
        '(D28)', () {
      final finished = session.copyWith(finishedAt: day.add(_minute));
      expect(finished.finishedAt, day.add(_minute));
      expect(
        finished.toJson()['finishedAtUs'],
        day.add(_minute).microsecondsSinceEpoch,
      );
      expect(session.toJson()['finishedAtUs'], isNull);
      expect(
        continuesSession(finished, programmeId: 'p1', at: day.add(_minute)),
        isFalse,
      );
    });
  });

  group('nextStep (D28)', () {
    final p = Programme(
      ruleTableVersion: 'v',
      sessionSeconds: 600,
      exercises: [_exercise('a', sets: 2), _exercise('b', sets: 1)],
    );
    final a = p.exercises[0];
    final b = p.exercises[1];
    final t = DateTime(2026, 11, 20);

    test('starts with the first exercise', () {
      expect(nextStep(p, const []), DoSet(a, 1));
    });

    test('the next set of the same exercise while it has sets left', () {
      expect(nextStep(p, [_set('a', t)]), DoSet(a, 2));
    });

    test('after an exercise\'s sets, the next exercise', () {
      expect(nextStep(p, [_set('a', t), _set('a', t)]), DoSet(b, 1));
    });

    test('after the last exercise, Finish session', () {
      expect(
        nextStep(p, [_set('a', t), _set('a', t), _set('b', t)]),
        const FinishSession(),
      );
      // Extra sets ("Do another set") change nothing.
      expect(
        nextStep(p, [_set('a', t), _set('a', t), _set('b', t), _set('b', t)]),
        const FinishSession(),
      );
    });

    test('an exercise left part-done stays the main action, even when an '
        'earlier one has sets left', () {
      final both = Programme(
        ruleTableVersion: 'v',
        sessionSeconds: 600,
        exercises: [_exercise('a', sets: 2), _exercise('b', sets: 2)],
      );
      expect(nextStep(both, [_set('b', t)]), DoSet(both.exercises[1], 2));
    });

    test('out of order: back to the first exercise with sets left', () {
      expect(nextStep(p, [_set('b', t)]), DoSet(a, 1));
      expect(nextStep(p, [_set('a', t), _set('b', t)]), DoSet(a, 2));
    });

    test('after Skip on the uncoached side, it moves on rather than '
        'offering the set again (D29)', () {
      final skipped = _set(
        'b',
        t,
        coachedSide: Side.left,
        selfReported: const SelfReportedSide(side: Side.right, done: false),
      );
      expect(
        nextStep(p, [_set('a', t), _set('a', t), skipped]),
        const FinishSession(),
      );
      // Not reported at all (the app closed during the other side): the
      // same.
      final unreported = _set('b', t, coachedSide: Side.left);
      expect(
        nextStep(p, [_set('a', t), _set('a', t), unreported]),
        const FinishSession(),
      );
      // Set 1 of 2 skipped: set 2 next, then the next exercise.
      final twoEach = Programme(
        ruleTableVersion: 'v',
        sessionSeconds: 600,
        exercises: [_exercise('b', sets: 2), _exercise('a', sets: 1)],
      );
      expect(nextStep(twoEach, [skipped]), DoSet(twoEach.exercises[0], 2));
      expect(
        nextStep(twoEach, [skipped, skipped]),
        DoSet(twoEach.exercises[1], 1),
      );
    });

    test('a set of an exercise no longer in the programme is ignored', () {
      expect(nextStep(p, [_set('gone', t)]), DoSet(a, 1));
    });

    test('nothing for an empty programme', () {
      expect(
        nextStep(
          Programme(ruleTableVersion: 'v', sessionSeconds: 1, exercises: []),
          const [],
        ),
        isNull,
      );
    });
  });

  group('coversProgramme', () {
    final p = Programme(
      ruleTableVersion: 'v',
      sessionSeconds: 600,
      exercises: [_exercise('a', sets: 2), _exercise('b', sets: 1)],
    );
    final t = DateTime(2026, 11, 20);

    test('needs every exercise with all its sets', () {
      expect(coversProgramme(p, [_set('a', t), _set('b', t)]), isFalse);
      expect(
        coversProgramme(p, [_set('a', t), _set('b', t), _set('a', t)]),
        isTrue,
      );
    });

    test('a set whose uncoached side was skipped does not count (D29)', () {
      final skipped = _set(
        'b',
        t,
        selfReported: const SelfReportedSide(side: Side.right, done: false),
      );
      final done = _set(
        'b',
        t,
        selfReported: const SelfReportedSide(side: Side.right, done: true),
      );
      expect(skipped.countsAsFullSet, isFalse);
      expect(done.countsAsFullSet, isTrue);
      expect(_set('b', t).countsAsFullSet, isTrue);
      // Coached side stored, other side not reported yet (Skip, or the
      // app closed): not a full set.
      final unreported = _set('b', t, coachedSide: Side.left);
      expect(unreported.countsAsFullSet, isFalse);
      expect(
        unreported
            .withOtherSide(const SelfReportedSide(side: Side.right, done: true))
            .countsAsFullSet,
        isTrue,
      );
      expect(
        coversProgramme(p, [_set('a', t), _set('a', t), unreported]),
        isFalse,
      );
      expect(
        coversProgramme(p, [_set('a', t), _set('a', t), skipped]),
        isFalse,
      );
      expect(coversProgramme(p, [_set('a', t), _set('a', t), done]), isTrue);
    });

    test('an empty programme is never complete', () {
      expect(
        coversProgramme(
          Programme(ruleTableVersion: 'v', sessionSeconds: 1, exercises: []),
          [_set('a', t)],
        ),
        isFalse,
      );
    });
  });

  test('SessionRecord duration runs to the last set', () {
    final t = DateTime(2026, 11, 20, 10);
    final s = SessionRecord(
      id: 1,
      programmeId: 'p',
      startedAt: t,
      completed: false,
      sets: [_set('a', t.add(const Duration(minutes: 5))), _set('b', t)],
    );
    expect(s.duration, const Duration(minutes: 6));
    expect(s.setsByExercise.keys, ['a', 'b']);
  });
}
