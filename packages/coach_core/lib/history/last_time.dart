import 'history_records.dart';

/// What home's "Last time" line says about one exercise (HO-1): when the
/// latest stored entry for it started, and its coached reps with and without
/// a form cue. Counts only: no grade (NF-6, D44).
final class LastTime {
  const LastTime({
    required this.startedAt,
    required this.withoutCue,
    required this.total,
  }) : assert(withoutCue >= 0 && withoutCue <= total);

  /// When the entry's first set started.
  final DateTime startedAt;

  /// Coached reps across all the entry's sets with no form rule flagged.
  final int withoutCue;

  /// Coached reps across all the entry's sets. Zero for a hold, or for a run
  /// left before the first rep. A per-side exercise counts its coached
  /// sides (both, if both are coached, R6); a self-reported side has no
  /// reps (D29).
  final int total;

  @override
  bool operator ==(Object other) =>
      other is LastTime &&
      other.startedAt == startedAt &&
      other.withoutCue == withoutCue &&
      other.total == total;

  @override
  int get hashCode => Object.hash(startedAt, withoutCue, total);

  @override
  String toString() => 'LastTime($startedAt: $withoutCue/$total)';
}

/// The latest entry for [exerciseId] among [entries], as [LastTime]; null if
/// the exercise has none. Entries in any state count, finished or not, as in
/// History (developer's decision, 7 Dec). "Latest" is by start time, then id,
/// as the repository orders entries; the input order does not matter.
LastTime? lastTimeFor(String exerciseId, List<ExerciseEntry> entries) {
  ExerciseEntry? latest;
  for (final e in entries) {
    if (e.exerciseId != exerciseId) continue;
    if (latest == null ||
        e.startedAt.isAfter(latest.startedAt) ||
        (e.startedAt == latest.startedAt && e.id > latest.id)) {
      latest = e;
    }
  }
  if (latest == null) return null;
  return LastTime(
    startedAt: latest.startedAt,
    withoutCue: latest.cleanReps,
    total: latest.totalReps,
  );
}
