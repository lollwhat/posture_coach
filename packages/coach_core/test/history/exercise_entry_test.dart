import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

final _start = DateTime.utc(2026, 12, 4, 9);

CompletedSet _set({
  String id = 'split_squat',
  List<List<String>> flags = const [[], []],
  Side? coachedSide,
  SelfReportedSide? selfReported,
}) => CompletedSet(
  exerciseId: id,
  exerciseName: 'Name of $id',
  startedAt: _start,
  finishedAt: _start.add(const Duration(minutes: 1)),
  isHold: false,
  held: Duration.zero,
  coachedSide: coachedSide,
  selfReported: selfReported,
  reps: [
    for (final (i, f) in flags.indexed)
      RepResult(
        number: i + 1,
        completedAt: Duration(milliseconds: 1500 * (i + 1)),
        flaggedRules: f,
      ),
  ],
);

ExerciseEntry _entry({
  int id = 0,
  List<CompletedSet>? sets,
  DateTime? finishedAt,
  FeelRating? feelRating,
}) => ExerciseEntry(
  id: id,
  exerciseId: 'split_squat',
  exerciseName: 'Split squat',
  startedAt: _start,
  sets: sets ?? [_set()],
  finishedAt: finishedAt,
  feelRating: feelRating,
);

void main() {
  group('ExerciseEntry construction (D40, D43(e))', () {
    test('defaults to id 0 and unfinished', () {
      final e = _entry();
      expect(e.id, 0);
      expect(e.finishedAt, isNull);
      expect(e.isFinished, isFalse);
      expect(e.feelRating, isNull);
    });

    test('takes 1 to maxSets sets', () {
      expect(_entry(sets: [_set()]).sets, hasLength(1));
      expect(_entry(sets: [_set(), _set()]).sets, hasLength(2));
      expect(() => _entry(sets: []), throwsArgumentError);
      expect(
        () => _entry(
          sets: List.generate(SetProgression.maxSets + 1, (_) => _set()),
        ),
        throwsArgumentError,
      );
    });

    test('rejects a set of another exercise', () {
      expect(
        () => _entry(
          sets: [
            _set(),
            _set(id: 'wall_slide'),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('rejects a negative id and an empty exercise id', () {
      expect(() => _entry(id: -1), throwsArgumentError);
      expect(
        () => ExerciseEntry(
          exerciseId: '',
          exerciseName: 'x',
          startedAt: _start,
          sets: [_set(id: '')],
        ),
        throwsArgumentError,
      );
    });

    test('finished at or after it started', () {
      expect(_entry(finishedAt: _start).isFinished, isTrue);
      expect(
        () => _entry(finishedAt: _start.subtract(const Duration(seconds: 1))),
        throwsArgumentError,
      );
    });

    test('sets are unmodifiable and keep their order', () {
      final first = _set(flags: [[]]);
      final second = _set(flags: [[], [], []]);
      final input = [first, second];
      final e = _entry(sets: input);
      input.clear();
      expect(e.sets, [first, second]);
      expect(() => e.sets.add(first), throwsUnsupportedError);
    });

    test('copyWith keeps the rules', () {
      final e = _entry();
      final stored = e.copyWith(
        id: 5,
        sets: [_set(), _set()],
        finishedAt: _start.add(const Duration(minutes: 3)),
        feelRating: FeelRating.aboutRight,
      );
      expect(stored.id, 5);
      expect(stored.sets, hasLength(2));
      expect(stored.feelRating, FeelRating.aboutRight);
      expect(stored.exerciseId, e.exerciseId);
      expect(stored.startedAt, e.startedAt);
      expect(() => e.copyWith(sets: []), throwsArgumentError);
      expect(
        () => e.copyWith(finishedAt: _start.subtract(const Duration(days: 1))),
        throwsArgumentError,
      );
    });
  });

  group('ExerciseEntry reps', () {
    test('clean and total reps across sets', () {
      final e = _entry(
        sets: [
          _set(
            flags: [
              [],
              ['partial_depth'],
              [],
            ],
          ),
          _set(
            flags: [
              ['partial_depth', 'trunk_lean'],
              [],
            ],
          ),
        ],
      );
      expect(e.totalReps, 5);
      expect(e.cleanReps, 3);
    });

    test('a set with no reps (a hold) adds none', () {
      final e = _entry(sets: [_set(flags: [])]);
      expect(e.totalReps, 0);
      expect(e.cleanReps, 0);
    });
  });

  group('ExerciseEntry other side (D29)', () {
    test('per set: not per side, done, skipped, not reported', () {
      final e = _entry(
        sets: [
          _set(
            coachedSide: Side.left,
            selfReported: const SelfReportedSide(side: Side.right, done: true),
          ),
          _set(
            coachedSide: Side.left,
            selfReported: const SelfReportedSide(side: Side.right, done: false),
          ),
        ],
      );
      expect(e.otherSides, [OtherSide.done, OtherSide.skipped]);
      expect(_entry().otherSides, [OtherSide.notPerSide]);
      expect(_entry(sets: [_set(coachedSide: Side.left)]).otherSides, [
        OtherSide.notReported,
      ]);
    });

    test('CompletedSet credit is unchanged (D29)', () {
      expect(
        _set(
          coachedSide: Side.left,
          selfReported: const SelfReportedSide(side: Side.right, done: false),
        ).countsAsFullSet,
        isFalse,
      );
      expect(_set(coachedSide: Side.left).countsAsFullSet, isFalse);
      expect(_set().countsAsFullSet, isTrue);
    });
  });
}
