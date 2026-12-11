import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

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

/// Through a JSON string, as storage does.
Map<String, Object?> _viaText(Map<String, Object?> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, Object?>;

void main() {
  group('serialisation round trip', () {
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
      expect(back.reps.where((r) => r.flagged), hasLength(2));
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
        expect(back.reps.where((r) => r.flagged), hasLength(1));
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

  group('isEmpty: a set with nothing done (polish, 10 Dec)', () {
    final at = DateTime.utc(2026, 12, 10, 16);

    test('no reps and no hold time is empty; one rep is not', () {
      expect(_set('wall_slide', at, flags: []).isEmpty, isTrue);
      expect(_set('wall_slide', at, flags: [[]]).isEmpty, isFalse);
    });

    test('a hold with time held is not empty', () {
      final hold = CompletedSet(
        exerciseId: 'plank',
        exerciseName: 'Plank',
        startedAt: at,
        finishedAt: at.add(const Duration(seconds: 30)),
        isHold: true,
        reps: const [],
        held: const Duration(seconds: 12),
      );
      expect(hold.isEmpty, isFalse);
    });

    test('a self-reported side counts only when done', () {
      SelfReportedSide right(bool done) =>
          SelfReportedSide(side: Side.right, done: done);
      expect(
        _set(
          'split_squat',
          at,
          flags: [],
          coachedSide: Side.left,
          selfReported: right(true),
        ).isEmpty,
        isFalse,
      );
      expect(
        _set(
          'split_squat',
          at,
          flags: [],
          coachedSide: Side.left,
          selfReported: right(false),
        ).isEmpty,
        isTrue,
      );
    });

    test('reps on the second coached side make it not empty', () {
      final left = _set('lunge', at, flags: [], coachedSide: Side.left);
      final right = _set('lunge', at, flags: [[]], coachedSide: Side.right);
      expect(left.withSecondSide(right).isEmpty, isFalse);
    });
  });
}
