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

CompletedSet _set(String id, DateTime at, {List<List<String>>? flags}) =>
    CompletedSet(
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

    test('malformed data is a FormatException, not a crash', () {
      expect(
        () => Programme.fromJson({'ruleTableVersion': 1}),
        throwsFormatException,
      );
      expect(
        () => CompletedSet.fromJson({'exerciseId': 'x'}),
        throwsFormatException,
      );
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
