import '../routines/routine_run.dart';
import '../routines/run_summary.dart';

/// Which week a [WeekGroup] is, as History's Routines view heads it (R5).
enum WeekKind {
  /// The week of today: "This week".
  thisWeek,

  /// The week before: "Last week".
  lastWeek,

  /// Any week before that, headed by its date range (developer's decision,
  /// R5: one group per week).
  earlier,
}

/// The items of one Monday-to-Sunday week (local time), as History's
/// Routines view lists them (R5). Weeks run as Home's week strip does
/// ([WeekActivity]).
final class WeekGroup<T> {
  WeekGroup._(this.monday, this.kind, List<T> items)
    : items = List.unmodifiable(items);

  /// Midnight starting the week's Monday, local time.
  final DateTime monday;

  /// Midnight starting the week's Sunday, local time: the last day of the
  /// week, for its date range.
  DateTime get sunday => DateTime(monday.year, monday.month, monday.day + 6);

  final WeekKind kind;

  /// In the order given, never empty. Unmodifiable.
  final List<T> items;
}

/// [newestFirst] in one [WeekGroup] per week that has any, newest week
/// first, each item placed by [at] (its start time) in the local time of
/// [now]. Weeks with no items get no group. An item dated after this week
/// (a clock moved back) goes in "This week", so nothing is hidden.
List<WeekGroup<T>> groupByWeek<T>(
  DateTime now,
  List<T> newestFirst,
  DateTime Function(T) at,
) {
  final thisMonday = _mondayOf(now);
  final lastMonday = DateTime(
    thisMonday.year,
    thisMonday.month,
    thisMonday.day - 7,
  );
  final byWeek = <DateTime, List<T>>{};
  for (final item in newestFirst) {
    var monday = _mondayOf(at(item));
    if (monday.isAfter(thisMonday)) monday = thisMonday;
    byWeek.putIfAbsent(monday, () => []).add(item);
  }
  final mondays = byWeek.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final m in mondays)
      WeekGroup._(
        m,
        m == thisMonday
            ? WeekKind.thisWeek
            : m == lastMonday
            ? WeekKind.lastWeek
            : WeekKind.earlier,
        byWeek[m]!,
      ),
  ];
}

/// Midnight starting the Monday of [t]'s week, local time. Built from the
/// date, not by subtracting 24 h steps, so a daylight-saving change does
/// not move it.
DateTime _mondayOf(DateTime t) {
  final l = t.toLocal();
  return DateTime(l.year, l.month, l.day - (l.weekday - 1));
}

/// The counts of one run's steps that its History row shows (R5): steps
/// with at least one stored set out of all steps, and steps skipped.
/// Counts only, never a grade (NF-6, D44). "Done" counts steps with stored sets, as the routine
/// summary does ([RoutineRunSummary.exercisesWithSets]).
final class RunTally {
  RunTally._({
    required this.total,
    required this.withSets,
    required this.skipped,
  });

  /// The tally of [steps], one per step of the run.
  factory RunTally.of(List<StepSummary> steps) => RunTally._(
    total: steps.length,
    withSets: steps.where((s) => s.sets > 0).length,
    skipped: steps.where((s) => s.result == StepResult.skipped).length,
  );

  /// Steps in the run.
  final int total;

  /// Steps with at least one stored set (done or partly done).
  final int withSets;

  /// Steps the user skipped.
  final int skipped;
}
