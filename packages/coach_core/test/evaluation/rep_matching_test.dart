import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

// Sprint module D5: matching the app's reps to a dataset's labelled reps by
// time overlap, not by script position.

AppRep app(int n, int startMs, int endMs) => AppRep(
  number: n,
  start: Duration(milliseconds: startMs),
  end: Duration(milliseconds: endMs),
);

LabelledRep label(int repetition, int startMs, int endMs) => LabelledRep(
  repetition: repetition,
  start: Duration(milliseconds: startMs),
  end: Duration(milliseconds: endMs),
  correct: true,
);

FrameResult frame(int ms, MovementPhase phase, {int? completes}) => FrameResult(
  timestamp: Duration(milliseconds: ms),
  plausible: true,
  driver: 0,
  phase: phase,
  repCount: completes ?? 0,
  completedRep: completes == null
      ? null
      : RepResult(
          number: completes,
          completedAt: Duration(milliseconds: ms),
          flaggedRules: const [],
        ),
);

void main() {
  group('RepSpanTracker', () {
    test('a rep that completes after the phase is back at the top keeps '
        'its excursion start', () {
      final t = RepSpanTracker();
      t.add(frame(0, MovementPhase.top));
      t.add(frame(100, MovementPhase.descending));
      t.add(frame(200, MovementPhase.bottom));
      t.add(frame(300, MovementPhase.top));
      final rep = t.add(frame(400, MovementPhase.top, completes: 1))!;
      expect(rep.start, const Duration(milliseconds: 100));
      expect(rep.end, const Duration(milliseconds: 400));
    });

    test('an aborted dip before the rep does not stretch it, and the next '
        'rep starts at its own excursion', () {
      final t = RepSpanTracker();
      t.add(frame(0, MovementPhase.top));
      t.add(frame(100, MovementPhase.descending));
      t.add(frame(200, MovementPhase.top));
      t.add(frame(300, MovementPhase.descending));
      t.add(frame(400, MovementPhase.top, completes: 1));
      t.add(frame(500, MovementPhase.top));
      t.add(frame(600, MovementPhase.descending));
      t.add(frame(700, MovementPhase.top, completes: 2));
      expect([for (final r in t.reps) r.start.inMilliseconds], [300, 600]);
    });
  });

  group('matchReps', () {
    test('pairs by time, so an extra rep before the first label does not '
        'shift the rest', () {
      // The app counts a rep at 0–800 ms where nothing is labelled; by
      // position, app rep 1 would be paired with label 1.
      final m = matchReps(
        [app(1, 0, 800), app(2, 1000, 2000), app(3, 2500, 3500)],
        [label(1, 950, 2100), label(2, 2400, 3450)],
      );
      expect(m.pairs, {0: 1, 1: 2});
      expect(m.missed, isEmpty);
      expect(m.unmatchedApp, {0: UnmatchedAppRep.extra});
      expect(m.extra, 1);
      expect(m.failed, isFalse);
    });

    test('lag into the next label is resolved by the larger overlap', () {
      // Each app rep ends 100 ms into the next label (smoothing lag).
      final m = matchReps(
        [app(1, 100, 1100), app(2, 1100, 2100)],
        [label(1, 0, 1000), label(2, 1000, 2000)],
      );
      expect(m.pairs, {0: 0, 1: 1});
      expect(m.multiOverlap, [0, 1]);
    });

    test('a labelled rep with no app rep is missed', () {
      final m = matchReps(
        [app(1, 0, 1000)],
        [label(1, 0, 1000), label(2, 1500, 2500)],
      );
      expect(m.pairs, {0: 0});
      expect(m.missed, [1]);
      expect(m.countedOutsideExcluded, 1);
    });

    test('one rep split in two: the larger part matches, the other is '
        'extra and listed for checking', () {
      final m = matchReps(
        [app(1, 0, 400), app(2, 400, 1000)],
        [label(1, 0, 1000)],
      );
      expect(m.pairs, {0: 1});
      expect(m.unmatchedApp, {0: UnmatchedAppRep.extra});
      expect(m.multiOverlap, [0]);
    });

    test('largest overlap first, not mutual best', () {
      // Label 1's best app rep is 2 (400 ms against 300 ms), but app 2
      // overlaps label 2 more (1000 ms), so app 2 goes to label 2 and then
      // app 1 to label 1. A mutual-best rule would leave app 1 and label 1
      // both unmatched.
      final m = matchReps(
        [app(1, 0, 300), app(2, 600, 2000)],
        [label(1, 0, 1000), label(2, 1000, 2000)],
      );
      expect(m.pairs, {0: 0, 1: 1});
      expect(m.missed, isEmpty);
    });

    test('a rep in an excluded rep\'s gap is not extra', () {
      final labels = [label(1, 0, 1000), label(3, 3000, 4000)];
      final inGap = [app(1, 0, 1000), app(2, 1500, 2500), app(3, 3000, 4000)];
      final excluded = matchReps(
        inGap,
        labels,
        excluded: [ExcludedRep(repetition: 2, reason: 'half-profile')],
      );
      expect(excluded.unmatchedApp, {1: UnmatchedAppRep.inExcludedRep});
      expect(excluded.extra, 0);
      expect(excluded.countedOutsideExcluded, 2);

      // The same rep with no excluded rep in that gap is extra.
      final none = matchReps(inGap, labels);
      expect(none.unmatchedApp, {1: UnmatchedAppRep.extra});
      // An excluded rep elsewhere (after label 3) does not cover this gap.
      final elsewhere = matchReps(
        inGap,
        labels,
        excluded: [ExcludedRep(repetition: 4, reason: 'half-profile')],
      );
      expect(elsewhere.unmatchedApp, {1: UnmatchedAppRep.extra});
    });

    test('a gap discounts no more app reps than it holds excluded reps', () {
      final m = matchReps(
        [
          app(1, 0, 1000),
          app(2, 1200, 1500),
          app(3, 1700, 2000),
          app(4, 3000, 4000),
        ],
        [label(1, 0, 1000), label(3, 3000, 4000)],
        excluded: [ExcludedRep(repetition: 2, reason: 'half-profile')],
      );
      expect(m.unmatchedApp, {
        1: UnmatchedAppRep.inExcludedRep,
        2: UnmatchedAppRep.extra,
      });
      expect(m.countedOutsideExcluded, 3);
    });

    test('excluded reps before the first and after the last label', () {
      final m = matchReps(
        [app(1, 0, 500), app(2, 1000, 2000), app(3, 2500, 3000)],
        [label(2, 1000, 2000)],
        excluded: [
          ExcludedRep(repetition: 1, reason: 'half-profile'),
          ExcludedRep(repetition: 3, reason: 'extra person'),
        ],
      );
      expect(m.unmatchedApp, {
        0: UnmatchedAppRep.inExcludedRep,
        2: UnmatchedAppRep.inExcludedRep,
      });
    });

    test('an app rep that overlaps a label is extra even next to an '
        'excluded rep', () {
      final m = matchReps(
        [app(1, 0, 600), app(2, 600, 1000)],
        [label(2, 0, 1000)],
        excluded: [ExcludedRep(repetition: 1, reason: 'half-profile')],
      );
      expect(m.unmatchedApp, {1: UnmatchedAppRep.extra});
    });

    test('matching fails, and says why, when nothing overlaps', () {
      expect(
        matchReps([app(1, 0, 500)], [label(1, 1000, 2000)]).failure,
        'no counted rep overlaps a labelled rep',
      );
      expect(
        matchReps([], [label(1, 1000, 2000)]).failure,
        'the app counted no reps',
      );
      expect(matchReps([app(1, 0, 500)], []).failure, 'no labelled reps');
    });
  });
}
