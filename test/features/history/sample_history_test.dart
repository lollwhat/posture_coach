import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/routine_run_repository.dart';
import 'package:posture_coach/features/history/routines_history.dart';
import 'package:posture_coach/features/history/sample_history.dart';
import 'package:posture_coach/features/history/user_data_store.dart';

/// (name, week, line) of each sample run, newest first.
Future<List<(String, WeekKind, String)>> _seed(DateTime now) async {
  final store = InMemoryUserDataStore();
  await addSampleHistory(store, now);
  final runs = await store.routineRuns.runs();
  final weeks = groupByWeek<StoredRun>(now, runs, (r) => r.startedAt);
  return [
    for (final w in weeks)
      for (final r in w.items)
        (r.routineName, w.kind, runLineText(r, runStepSummaries(r))),
  ];
}

void main() {
  test('adds a run of each kind, by week (R5 iPhone check)', () async {
    final runs = await _seed(DateTime(2026, 12, 9, 12)); // Wednesday
    expect(runs, [
      (
        'Morning plan (sample)',
        WeekKind.thisWeek,
        'Wed 9 Dec · 3 of 4 exercises with saved sets, 1 skipped',
      ),
      (
        'Wall slide',
        WeekKind.thisWeek,
        'Wed 9 Dec · 9 of 10 reps without a form cue',
      ),
      ('Split squat', WeekKind.thisWeek, 'Wed 9 Dec · skipped'),
      (
        'Evening legs (sample)',
        WeekKind.lastWeek,
        'Thu 3 Dec · ended early, 1 of 2 exercises with saved sets',
      ),
      (
        'Upper body',
        WeekKind.lastWeek,
        'Tue 1 Dec · 19 of 20 reps without a form cue',
      ),
      (
        'Full routine (sample)',
        WeekKind.earlier,
        'Fri 27 Nov · unfinished, 1 of 3 exercises with saved sets',
      ),
      ('Wall slide', WeekKind.earlier, 'Fri 20 Nov · ended early, not started'),
      (
        'Morning plan (sample)',
        WeekKind.earlier,
        'Wed 28 Oct · 2 of 2 exercises with saved sets',
      ),
    ]);
  });

  test(
    'stores the preset run as a preset and leaves no run in progress',
    () async {
      final store = InMemoryUserDataStore();
      await addSampleHistory(store, DateTime(2026, 12, 9, 12));
      final runs = await store.routineRuns.runs();
      expect(runs.where((r) => r.presetId == 'upper_body'), hasLength(1));
      expect(runs.where((r) => r.status == RunStatus.inProgress), isEmpty);
      expect(await store.routines.list(), isEmpty);
      final rated = (await store.exerciseHistory.entries()).where(
        (e) => e.feelRating != null,
      );
      expect(rated, hasLength(1));
    },
  );

  test('on a Monday morning, this week\'s runs stay in this week, before '
      'now', () async {
    final now = DateTime(2026, 12, 7, 2); // Monday, 2 am
    final runs = await _seed(now);
    expect(runs.where((r) => r.$2 == WeekKind.thisWeek).map((r) => r.$1), [
      'Morning plan (sample)',
      'Wall slide',
      'Split squat',
    ]);
    final store = InMemoryUserDataStore();
    await addSampleHistory(store, now);
    final starts = (await store.routineRuns.runs()).map((r) => r.startedAt);
    expect(starts.where((t) => t.isAfter(now)), isEmpty);
  });
}
