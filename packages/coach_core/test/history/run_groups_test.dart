import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

/// History's Routines view: runs grouped by week, and each run's counts
/// (R5).
void main() {
  group('groupByWeek', () {
    // Wednesday 9 Dec 2026.
    final now = DateTime(2026, 12, 9, 12);
    List<WeekGroup<DateTime>> group(List<DateTime> newestFirst) =>
        groupByWeek(now, newestFirst, (t) => t);

    test('nothing gives no groups', () {
      expect(group(const []), isEmpty);
    });

    test('this week, last week, then one group per earlier week, newest '
        'first; weeks without runs get none', () {
      final groups = group([
        DateTime(2026, 12, 9, 8), // this week (Wednesday)
        DateTime(2026, 12, 7, 0, 0), // this week, first instant
        DateTime(2026, 12, 6, 23, 59), // last week, last minute
        DateTime(2026, 11, 30, 9), // last week, Monday
        DateTime(2026, 11, 18, 9), // week of 16 Nov (23 Nov's week empty)
        DateTime(2026, 11, 16, 9), // week of 16 Nov
      ]);
      expect(
        [for (final g in groups) g.kind],
        [WeekKind.thisWeek, WeekKind.lastWeek, WeekKind.earlier],
      );
      expect(
        [for (final g in groups) g.monday],
        [DateTime(2026, 12, 7), DateTime(2026, 11, 30), DateTime(2026, 11, 16)],
      );
      expect([for (final g in groups) g.items.length], [2, 2, 2]);
      expect(groups[2].sunday, DateTime(2026, 11, 22));
    });

    test('keeps the order given inside a week', () {
      final a = DateTime(2026, 12, 8, 9);
      final b = DateTime(2026, 12, 8, 18);
      // Given oldest first on purpose: the order is the caller's.
      expect(group([a, b]).single.items, [a, b]);
    });

    test('a run dated after this week (clock moved back) stays visible in '
        'this week', () {
      final groups = group([DateTime(2026, 12, 20)]);
      expect(groups.single.kind, WeekKind.thisWeek);
      expect(groups.single.monday, DateTime(2026, 12, 7));
    });

    test('with only older runs, the first group is not called this week', () {
      final groups = group([DateTime(2026, 10, 1)]);
      expect(groups.single.kind, WeekKind.earlier);
      expect(groups.single.monday, DateTime(2026, 9, 28));
    });

    test('a week across a month end has its Sunday in the next month', () {
      final groups = group([DateTime(2026, 11, 1, 20)]);
      // Monday 26 Oct to Sunday 1 Nov.
      expect(groups.single.monday, DateTime(2026, 10, 26));
      expect(groups.single.sunday, DateTime(2026, 11, 1));
    });
  });

  group('RunTally', () {
    final t = DateTime(2026, 12, 9, 9);
    CompletedSet set(List<List<String>> flags) => CompletedSet(
      exerciseId: 'wall_slide',
      exerciseName: 'Wall slide',
      startedAt: t,
      finishedAt: t,
      isHold: false,
      held: Duration.zero,
      reps: [
        for (final (i, f) in flags.indexed)
          RepResult(
            number: i + 1,
            completedAt: Duration(seconds: i),
            flaggedRules: f,
          ),
      ],
    );
    ExerciseEntry entry(List<CompletedSet> sets) => ExerciseEntry(
      id: 1,
      exerciseId: 'wall_slide',
      exerciseName: 'Wall slide',
      startedAt: t,
      sets: sets,
    );
    final step = RoutineStep(
      exerciseId: 'wall_slide',
      dose: Dose(sets: 2, reps: 3, restSeconds: 30),
    );
    StepSummary summary(StepResult r, [ExerciseEntry? e]) =>
        StepSummary(step: step, result: r, entry: e);

    test('counts steps with sets as done, and skipped steps', () {
      final tally = RunTally.of([
        summary(
          StepResult.done,
          entry([
            set([
              [],
              ['elbows'],
              [],
            ]),
            set([[], [], []]),
          ]),
        ),
        summary(StepResult.skipped),
        summary(
          StepResult.partlyDone,
          entry([
            set([
              ['elbows', 'depth'],
              [],
            ]),
          ]),
        ),
        // Ended before a set was saved: partly done but nothing stored.
        summary(StepResult.partlyDone),
        summary(StepResult.notReached),
      ]);
      expect(tally.total, 5);
      expect(tally.withSets, 2);
      expect(tally.skipped, 1);
    });

    test('a run with every step skipped has nothing done', () {
      final tally = RunTally.of([
        summary(StepResult.skipped),
        summary(StepResult.skipped),
      ]);
      expect(tally.withSets, 0);
      expect(tally.skipped, 2);
    });
  });
}
