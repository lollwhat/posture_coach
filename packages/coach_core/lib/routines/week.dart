/// The days of one week, Monday to Sunday, on which a run finished (R4):
/// Home's week strip and its "n sessions this week". A count only: no
/// streak, and nothing is lost when a week is missed (NF-6).
final class WeekActivity {
  WeekActivity._(this.monday, this.today, List<bool> done, this.sessions)
    : done = List.unmodifiable(done);

  /// The week of [now] (local time), counting each of [finishedAt] (the
  /// finish times of finished runs) that falls inside it.
  factory WeekActivity.of(DateTime now, Iterable<DateTime> finishedAt) {
    final local = now.toLocal();
    final monday = DateTime(
      local.year,
      local.month,
      local.day - (local.weekday - 1),
    );
    // Built from the date, not by adding 7 × 24 h: a daylight-saving change
    // inside the week would move a day boundary.
    final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
    final done = List.filled(7, false);
    var sessions = 0;
    for (final t in finishedAt) {
      final l = t.toLocal();
      if (l.isBefore(monday) || !l.isBefore(nextMonday)) continue;
      sessions++;
      done[l.weekday - 1] = true;
    }
    return WeekActivity._(monday, local.weekday - 1, done, sessions);
  }

  /// Midnight starting the week's Monday, local time.
  final DateTime monday;

  /// Today's index in [done]: 0 is Monday, 6 is Sunday.
  final int today;

  /// For each day, Monday first: whether a run finished on it. Unmodifiable.
  final List<bool> done;

  /// Finished runs this week.
  final int sessions;
}

/// What a stored run says about which routine it ran: a stored routine's
/// id, a preset's id, or neither (a single exercise, or a routine deleted
/// since).
typedef RunSource = ({int? routineId, String? presetId});

/// The run Home's routine card shows (R4): the first of [runsNewestFirst]
/// that ran a stored routine [isRoutine] still has, or a preset
/// [isPreset] still offers, whatever its end state. Single-exercise runs
/// and runs of deleted routines are passed over. Null when there is none:
/// the card then shows the first preset.
int? lastRoutineRun(
  List<RunSource> runsNewestFirst, {
  required bool Function(int routineId) isRoutine,
  required bool Function(String presetId) isPreset,
}) {
  for (final (i, run) in runsNewestFirst.indexed) {
    if (run.routineId case final id? when isRoutine(id)) return i;
    if (run.presetId case final id? when isPreset(id)) return i;
  }
  return null;
}
