import 'dart:math';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

final _start = DateTime.utc(2026, 12, 4, 9);

ExerciseEntry _entry({
  int id = 7,
  String exerciseId = 'wall_slide',
  bool finished = true,
  FeelRating? rating,
  int sets = 1,
}) => ExerciseEntry(
  id: id,
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: _start,
  finishedAt: finished ? _start.add(const Duration(minutes: 4)) : null,
  feelRating: rating,
  sets: [
    for (var i = 0; i < sets; i++)
      CompletedSet(
        exerciseId: exerciseId,
        exerciseName: 'Name of $exerciseId',
        startedAt: _start,
        finishedAt: _start.add(const Duration(minutes: 1)),
        isHold: false,
        held: Duration.zero,
        reps: const [],
      ),
  ],
);

int? _offer(SetLevel level, ExerciseEntry? last) =>
    setsToOffer(exerciseId: 'wall_slide', level: level, lastEntry: last);

/// What D30 says, written independently of [setsToOffer].
int? _reference(String exerciseId, SetLevel level, ExerciseEntry? last) {
  final eligible =
      last != null &&
      last.exerciseId == exerciseId &&
      last.finishedAt != null &&
      last.id > 0 &&
      (last.feelRating == FeelRating.tooEasy ||
          last.feelRating == FeelRating.aboutRight) &&
      level.offerAnsweredAfter != last.id &&
      level.sets < SetProgression.maxSets;
  return eligible ? level.sets + 1 : null;
}

void main() {
  group('setsToOffer per exercise, every rating x current sets (D30)', () {
    const expected = {
      (FeelRating.tooEasy, 1): 2,
      (FeelRating.aboutRight, 1): 2,
      (FeelRating.tooHard, 1): null,
      (null, 1): null,
      (FeelRating.tooEasy, 2): null,
      (FeelRating.aboutRight, 2): null,
      (FeelRating.tooHard, 2): null,
      (null, 2): null,
    };
    for (final rating in <FeelRating?>[...FeelRating.values, null]) {
      for (final sets in [1, 2]) {
        test('${rating?.name ?? 'no rating'} at $sets set(s) offers '
            '${expected[(rating, sets)] ?? 'nothing'}', () {
          expect(
            _offer(SetLevel(sets: sets), _entry(rating: rating, sets: sets)),
            expected[(rating, sets)],
          );
        });
      }
    }
  });

  group('setsToOffer per exercise, when no offer is made', () {
    final level = SetLevel();

    test('no entry yet', () {
      expect(_offer(level, null), isNull);
    });

    test('the latest entry is not finished', () {
      expect(
        _offer(level, _entry(finished: false, rating: FeelRating.tooEasy)),
        isNull,
      );
    });

    test('the entry is not stored yet (id 0)', () {
      expect(_offer(level, _entry(id: 0, rating: FeelRating.tooEasy)), isNull);
    });

    test("another exercise's entry never counts", () {
      expect(
        _offer(
          level,
          _entry(exerciseId: 'split_squat', rating: FeelRating.tooEasy),
        ),
        isNull,
      );
    });

    test('the offer after that entry was already answered', () {
      final last = _entry(id: 7, rating: FeelRating.aboutRight);
      expect(_offer(SetLevel(offerAnsweredAfter: 7), last), isNull);
      // A later rated entry offers again.
      expect(
        _offer(
          SetLevel(offerAnsweredAfter: 7),
          _entry(id: 8, rating: FeelRating.aboutRight),
        ),
        2,
      );
    });
  });

  group('answerOffer per exercise', () {
    test('accept moves to 2 sets and records the entry', () {
      expect(
        answerOffer(SetLevel(), entryId: 7, offered: 2, accepted: true),
        SetLevel(sets: 2, offerAnsweredAfter: 7),
      );
    });

    test('decline stays at 1 set and the offer is not made again', () {
      final after = answerOffer(
        SetLevel(),
        entryId: 7,
        offered: 2,
        accepted: false,
      );
      expect(after, SetLevel(sets: 1, offerAnsweredAfter: 7));
      expect(_offer(after, _entry(id: 7, rating: FeelRating.tooEasy)), isNull);
    });

    test('an entry not stored yet is rejected', () {
      expect(
        () => answerOffer(SetLevel(), entryId: 0, offered: 2, accepted: true),
        throwsArgumentError,
      );
    });

    test('an offer above the cap or not one more is rejected', () {
      expect(
        () => answerOffer(
          SetLevel(sets: 2),
          entryId: 7,
          offered: 3,
          accepted: true,
        ),
        throwsArgumentError,
      );
      expect(
        () => answerOffer(SetLevel(), entryId: 7, offered: 1, accepted: true),
        throwsArgumentError,
      );
    });

    test('accepting every offer stops at the cap', () {
      var level = SetLevel();
      for (var id = 1; id <= 5; id++) {
        final offered = _offer(
          level,
          _entry(id: id, rating: FeelRating.tooEasy, sets: level.sets),
        );
        if (offered == null) break;
        level = answerOffer(
          level,
          entryId: id,
          offered: offered,
          accepted: true,
        );
      }
      expect(level.sets, SetProgression.maxSets);
    });
  });

  group('setsToOffer per exercise, seeded cases against D30', () {
    const exercises = ['wall_slide', 'split_squat'];
    final ratings = <FeelRating?>[...FeelRating.values, null];

    test('matches the reference on 2000 generated cases', () {
      final rnd = Random(43);
      for (var i = 0; i < 2000; i++) {
        final sets = 1 + rnd.nextInt(SetProgression.maxSets);
        final level = SetLevel(
          sets: sets,
          offerAnsweredAfter: rnd.nextBool() ? rnd.nextInt(4) : null,
        );
        final last = rnd.nextInt(6) == 0
            ? null
            : _entry(
                id: rnd.nextInt(4),
                exerciseId: exercises[rnd.nextInt(2)],
                finished: rnd.nextInt(4) != 0,
                rating: ratings[rnd.nextInt(ratings.length)],
                sets: 1 + rnd.nextInt(SetProgression.maxSets),
              );
        final target = exercises[rnd.nextInt(2)];
        expect(
          setsToOffer(exerciseId: target, level: level, lastEntry: last),
          _reference(target, level, last),
          reason: 'case $i: $target, $level, ${last?.toJson()}',
        );
      }
    });

    test("one exercise's entries never change another's offer", () {
      final rnd = Random(44);
      for (var i = 0; i < 500; i++) {
        final level = SetLevel(sets: 1 + rnd.nextInt(2));
        final other = _entry(
          id: rnd.nextInt(4),
          exerciseId: 'split_squat',
          finished: rnd.nextBool(),
          rating: ratings[rnd.nextInt(ratings.length)],
        );
        expect(
          setsToOffer(exerciseId: 'wall_slide', level: level, lastEntry: other),
          isNull,
        );
      }
    });
  });
}
