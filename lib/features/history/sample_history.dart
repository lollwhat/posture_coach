import 'package:coach_core/coach_core.dart';

import 'routine_run_repository.dart' show shownInHistory;
import 'user_data_store.dart';

/// Sample routine runs and exercise entries for the developer's iPhone
/// check of History (R5), so every run line and step line can be seen
/// without doing the exercises. Reached from the developer screens only,
/// which a normal release build does not have.
///
/// Adds, relative to [now] (this week = since Monday of [now]'s week):
/// - this week: a finished four-step routine (done, partly done, skipped,
///   done), a single exercise done and a single exercise skipped;
/// - last week: a routine ended early and a run of the Upper body preset;
/// - two weeks back: a routine closed as unfinished;
/// - three weeks back: a single exercise ended before a set was saved;
/// - about six weeks back: a finished routine, its first entry rated.
///
/// The Routines view lists only routine runs with a saved set
/// ([shownInHistory], 9 Dec and D57): the three single exercises are
/// stored as single (the done one shows under Exercises) and are not
/// listed there. Home counts only the done one (since 10 Dec).
///
/// Routines are not saved (id 0), so Home's routine list is unchanged.
/// Closing the unfinished run also closes any other run still in progress,
/// as starting the app would.
Future<void> addSampleHistory(UserDataStore store, DateTime now) async {
  final today = DateTime(now.year, now.month, now.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  // [hoursAgo] (at most 6) hours before [now], squeezed into the time
  // since Monday 00:00 early in the week: never before Monday or after
  // [now], and in the same order.
  final span = now.difference(monday) < const Duration(hours: 6)
      ? now.difference(monday)
      : const Duration(hours: 6);
  DateTime thisWeek(int hoursAgo) => now.subtract(span * (hoursAgo / 6));

  final s = _Seeder(store);

  await s.run(
    'Morning plan (sample)',
    at: thisWeek(1),
    steps: [
      s.wall(
        sets: 2,
        flags: [
          [
            [],
            ['uneven_elbow_height'],
            [],
            [],
            [],
            [],
            [],
            [],
            [],
            [],
          ],
          [[], [], [], [], [], [], [], [], [], []],
        ],
      ),
      s.split(
        result: StepResult.partlyDone,
        sets: 2,
        flags: [
          [
            ['partial_depth'],
            [],
            [],
            ['trunk_lean'],
            [],
            [],
            [],
          ],
        ],
      ),
      s.skipped('wall_slide', sets: 2),
      s.split(
        sets: 2,
        flags: [
          [[], [], [], [], [], [], [], [], [], []],
          [
            [],
            [],
            [],
            [],
            [],
            [],
            [],
            [],
            ['partial_depth'],
            [],
          ],
        ],
      ),
    ],
  );
  await s.run(
    'Wall slide',
    single: true,
    at: thisWeek(3),
    steps: [
      s.wall(
        sets: 1,
        flags: [
          [
            [],
            [],
            [],
            [],
            [],
            [],
            [],
            ['partial_range'],
            [],
            [],
          ],
        ],
      ),
    ],
  );
  await s.run(
    'Split squat',
    single: true,
    at: thisWeek(5),
    steps: [s.skipped('split_squat', sets: 1)],
  );

  await s.run(
    'Evening legs (sample)',
    at: monday.subtract(const Duration(days: 4, hours: -19)),
    end: _End.endedEarly,
    steps: [
      s.split(
        sets: 2,
        flags: [
          [[], [], [], [], [], [], [], [], [], []],
          [
            [],
            ['trunk_lean'],
            [],
            [],
            [],
            [],
            [],
            [],
            [],
            [],
          ],
        ],
      ),
      s.notReached('wall_slide', sets: 2),
    ],
  );
  await s.run(
    'Upper body',
    at: monday.subtract(const Duration(days: 6, hours: -8)),
    presetId: 'upper_body',
    steps: [
      s.wall(
        sets: 2,
        flags: [
          [[], [], [], [], [], [], [], [], [], []],
          [
            [],
            [],
            [],
            [],
            ['uneven_elbow_height'],
            [],
            [],
            [],
            [],
            [],
          ],
        ],
      ),
    ],
  );

  await s.run(
    'Full routine (sample)',
    at: monday.subtract(const Duration(days: 10, hours: -18)),
    end: _End.unfinished,
    steps: [
      s.wall(
        sets: 2,
        flags: [
          [[], [], [], [], [], [], [], [], [], []],
          [[], [], [], [], [], [], [], [], [], []],
        ],
      ),
      s.notReached('split_squat', sets: 2),
      s.notReached('wall_slide', sets: 2),
    ],
  );

  await s.run(
    'Wall slide',
    single: true,
    at: monday.subtract(const Duration(days: 17, hours: -7)),
    end: _End.endedEarly,
    steps: [s.notReached('wall_slide', sets: 1)],
  );

  await s.run(
    'Morning plan (sample)',
    at: monday.subtract(const Duration(days: 40, hours: -7)),
    rateFirst: FeelRating.aboutRight,
    steps: [
      s.wall(
        sets: 2,
        flags: [
          [
            [],
            [],
            ['partial_range'],
            [],
            [],
            [],
            [],
            [],
            [],
            [],
          ],
          [[], [], [], [], [], [], [], [], [], []],
        ],
      ),
      s.split(
        sets: 1,
        flags: [
          [[], [], [], [], [], [], [], [], [], []],
        ],
      ),
    ],
  );
}

/// How a sample run ends.
enum _End { finished, endedEarly, unfinished }

/// A sample step: its exercise and dose, its result and the flags of each
/// saved set's reps (none: no entry).
typedef _Step = ({
  String exerciseId,
  int sets,
  StepResult result,
  List<List<List<String>>> flags,
});

final class _Seeder {
  _Seeder(this._store);

  final UserDataStore _store;

  _Step wall({
    required int sets,
    required List<List<List<String>>> flags,
    StepResult result = StepResult.done,
  }) => (exerciseId: 'wall_slide', sets: sets, result: result, flags: flags);

  _Step split({
    required int sets,
    required List<List<List<String>>> flags,
    StepResult result = StepResult.done,
  }) => (exerciseId: 'split_squat', sets: sets, result: result, flags: flags);

  _Step skipped(String exerciseId, {required int sets}) => (
    exerciseId: exerciseId,
    sets: sets,
    result: StepResult.skipped,
    flags: const [],
  );

  /// A step the run did not reach: left without an outcome.
  _Step notReached(String exerciseId, {required int sets}) => (
    exerciseId: exerciseId,
    sets: sets,
    result: StepResult.notReached,
    flags: const [],
  );

  static const _names = {
    'wall_slide': 'Wall slide',
    'split_squat': 'Split squat',
  };

  /// Stores a run of [steps] named [name] at [at]. Steps up to the first
  /// not-reached one get their outcomes; then the run ends as [end].
  Future<void> run(
    String name, {
    required DateTime at,
    required List<_Step> steps,
    _End end = _End.finished,
    String? presetId,
    FeelRating? rateFirst,
    bool single = false,
  }) async {
    final routine = Routine(
      name: name,
      isPreset: presetId != null,
      steps: [
        for (final step in steps)
          RoutineStep(
            exerciseId: step.exerciseId,
            dose: Dose(sets: step.sets, reps: 10, restSeconds: 30),
          ),
      ],
    );
    final runs = _store.routineRuns;
    final history = _store.exerciseHistory;
    final runId = await runs.startRun(
      routine,
      at,
      presetId: presetId,
      single: single,
    );
    var clock = at;
    int? firstEntry;
    for (final (i, step) in steps.indexed) {
      if (step.result == StepResult.notReached) break;
      int? entryId;
      for (final flags in step.flags) {
        final started = clock;
        clock = clock.add(Duration(seconds: 3 * flags.length + 5));
        final set = _set(step.exerciseId, started, clock, flags);
        if (entryId == null) {
          entryId = await history.startEntry(set);
        } else {
          await history.addSet(entryId, set);
        }
        clock = clock.add(const Duration(seconds: 30));
      }
      if (entryId != null) {
        await history.finishEntry(entryId, clock);
        firstEntry ??= entryId;
      }
      await runs.recordStep(
        runId,
        i,
        StepOutcome(step.result, entryId: entryId),
      );
    }
    if (rateFirst != null && firstEntry != null) {
      await _store.exerciseHistory.rateEntry(firstEntry, rateFirst);
    }
    final endAt = clock.add(const Duration(minutes: 1));
    switch (end) {
      case _End.finished:
        await runs.finishRun(runId, endAt);
      case _End.endedEarly:
        await runs.endEarly(runId, endAt);
      case _End.unfinished:
        await runs.closeUnfinished();
    }
  }

  CompletedSet _set(
    String exerciseId,
    DateTime started,
    DateTime finished,
    List<List<String>> flags,
  ) => CompletedSet(
    exerciseId: exerciseId,
    exerciseName: _names[exerciseId]!,
    startedAt: started,
    finishedAt: finished,
    isHold: false,
    held: Duration.zero,
    coachedSide: exerciseId == 'split_squat' ? Side.left : null,
    reps: [
      for (final (i, f) in flags.indexed)
        RepResult(
          number: i + 1,
          completedAt: Duration(seconds: 3 * (i + 1)),
          flaggedRules: f,
        ),
    ],
  );
}
