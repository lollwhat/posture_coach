import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

final _day1 = DateTime.utc(2026, 12, 1, 9);

CompletedSet _set(
  String exerciseId,
  DateTime at,
  List<List<String>> flags, {
  Side? coachedSide,
  SelfReportedSide? selfReported,
}) => CompletedSet(
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: at,
  finishedAt: at.add(const Duration(minutes: 1)),
  isHold: false,
  held: Duration.zero,
  coachedSide: coachedSide,
  selfReported: selfReported,
  reps: [
    for (final (i, f) in flags.indexed)
      RepResult(
        number: i + 1,
        completedAt: Duration(seconds: i + 1),
        flaggedRules: f,
      ),
  ],
);

ExerciseEntry _entry(
  int id,
  String exerciseId,
  DateTime at, {
  List<List<List<String>>> sets = const [
    [[], []],
  ],
  bool finished = true,
}) => ExerciseEntry(
  id: id,
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: at,
  finishedAt: finished ? at.add(const Duration(minutes: 5)) : null,
  sets: [for (final s in sets) _set(exerciseId, at, s)],
);

void main() {
  group('lastTimeFor (HO-1)', () {
    test('no entries, nothing', () {
      expect(lastTimeFor('wall_slide', []), isNull);
    });

    test('only other exercises, nothing', () {
      expect(
        lastTimeFor('wall_slide', [_entry(1, 'split_squat', _day1)]),
        isNull,
      );
    });

    test(
      'the latest entry of the exercise, by start time, in any input order',
      () {
        final older = _entry(1, 'wall_slide', _day1);
        final newer = _entry(
          2,
          'wall_slide',
          _day1.add(const Duration(days: 2)),
          sets: [
            [
              [],
              ['elbows_off_wall'],
              [],
            ],
          ],
        );
        final other = _entry(
          3,
          'split_squat',
          _day1.add(const Duration(days: 5)),
        );
        for (final order in [
          [older, newer, other],
          [newer, other, older],
          [other, older, newer],
        ]) {
          expect(
            lastTimeFor('wall_slide', order),
            LastTime(
              startedAt: _day1.add(const Duration(days: 2)),
              withoutCue: 2,
              total: 3,
            ),
          );
        }
      },
    );

    test('the same start time: the higher id is the latest', () {
      final first = _entry(
        1,
        'wall_slide',
        _day1,
        sets: [
          [[], []],
        ],
      );
      final second = _entry(
        2,
        'wall_slide',
        _day1,
        sets: [
          [
            [],
            ['x'],
            ['x'],
          ],
        ],
      );
      expect(lastTimeFor('wall_slide', [second, first])?.total, 3);
      expect(lastTimeFor('wall_slide', [first, second])?.total, 3);
    });

    test('an unfinished entry counts, as in History', () {
      final done = _entry(1, 'wall_slide', _day1);
      final unfinished = _entry(
        2,
        'wall_slide',
        _day1.add(const Duration(days: 1)),
        sets: [
          [
            ['x'],
          ],
        ],
        finished: false,
      );
      expect(
        lastTimeFor('wall_slide', [done, unfinished]),
        LastTime(
          startedAt: _day1.add(const Duration(days: 1)),
          withoutCue: 0,
          total: 1,
        ),
      );
    });

    test('reps are summed over all sets of the entry', () {
      final entry = _entry(
        1,
        'wall_slide',
        _day1,
        sets: [
          [
            [],
            ['x'],
          ],
          [
            [],
            [],
            ['y'],
          ],
        ],
      );
      final last = lastTimeFor('wall_slide', [entry])!;
      expect((last.withoutCue, last.total), (3, 5));
    });

    test('a run with no coached reps has a total of zero', () {
      final last = lastTimeFor('wall_slide', [
        _entry(1, 'wall_slide', _day1, sets: [[]]),
      ])!;
      expect((last.withoutCue, last.total), (0, 0));
    });

    test('the self-reported side adds no reps (D29)', () {
      final entry = ExerciseEntry(
        id: 1,
        exerciseId: 'split_squat',
        exerciseName: 'Split squat',
        startedAt: _day1,
        finishedAt: _day1.add(const Duration(minutes: 3)),
        sets: [
          _set(
            'split_squat',
            _day1,
            [
              [],
              ['x'],
            ],
            coachedSide: Side.left,
            selfReported: const SelfReportedSide(side: Side.right, done: true),
          ),
        ],
      );
      final last = lastTimeFor('split_squat', [entry])!;
      expect((last.withoutCue, last.total), (1, 2));
    });
  });
}
