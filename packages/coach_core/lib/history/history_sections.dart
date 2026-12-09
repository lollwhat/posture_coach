import 'history_records.dart';

/// One bar of a History chart: an entry's reps across its sets, split into
/// reps without and with a form cue (M10). Counts only, never a grade.
final class HistoryChartPoint {
  const HistoryChartPoint({
    required this.entryId,
    required this.startedAt,
    required this.withoutCue,
    required this.total,
    required this.finished,
  });

  /// The entry this bar shows.
  final int entryId;

  /// When the entry's first set started.
  final DateTime startedAt;

  /// Reps with no form rule flagged.
  final int withoutCue;

  /// Reps the camera counted, on every coached side (R6); never a
  /// self-reported side (D29).
  final int total;

  /// Reps with at least one form cue.
  int get withCue => total - withoutCue;

  /// False for a run that ended before its final summary was left; its
  /// sets still count (developer's decision, M10).
  final bool finished;

  @override
  bool operator ==(Object other) =>
      other is HistoryChartPoint &&
      other.entryId == entryId &&
      other.startedAt == startedAt &&
      other.withoutCue == withoutCue &&
      other.total == total &&
      other.finished == finished;

  @override
  int get hashCode =>
      Object.hash(entryId, startedAt, withoutCue, total, finished);

  @override
  String toString() =>
      'HistoryChartPoint($entryId: $withoutCue/$total'
      '${finished ? '' : ', unfinished'})';
}

/// One exercise's part of the History screen (M10): its chart, then its
/// entries.
final class HistorySection {
  HistorySection._({
    required this.exerciseId,
    required this.exerciseName,
    required List<ExerciseEntry> entries,
    required List<HistoryChartPoint> chart,
  }) : entries = List.unmodifiable(entries),
       chart = List.unmodifiable(chart);

  final String exerciseId;

  /// The name stored with the newest entry.
  final String exerciseName;

  /// Every entry of the exercise, newest first, finished or not.
  final List<ExerciseEntry> entries;

  /// The newest [historyChartEntries] entries, oldest first.
  final List<HistoryChartPoint> chart;
}

/// How many past entries a History chart shows (developer's decision, M10):
/// ten bars still fit a small phone at a readable width, and ten is about
/// two weeks of near-daily runs. Older entries stay in the list.
const historyChartEntries = 10;

/// Groups [entries] into one [HistorySection] per exercise that has
/// entries (M10). Sections follow [catalogueOrder] (the home catalogue's
/// exercise order); an exercise not in it (for example one removed from
/// the content after it was done) comes after them, in the order of its
/// newest entry, so no stored run is hidden.
///
/// Within a section, entries are newest first by start time, then id, as
/// the repository returns them; the input order does not matter.
List<HistorySection> historySections(
  List<ExerciseEntry> entries,
  List<String> catalogueOrder, {
  int chartEntries = historyChartEntries,
}) {
  if (chartEntries < 1) {
    throw ArgumentError.value(chartEntries, 'chartEntries', 'must be >= 1');
  }
  final sorted = [...entries]
    ..sort(
      (a, b) => a.startedAt != b.startedAt
          ? b.startedAt.compareTo(a.startedAt)
          : b.id.compareTo(a.id),
    );
  final byExercise = <String, List<ExerciseEntry>>{};
  for (final e in sorted) {
    byExercise.putIfAbsent(e.exerciseId, () => []).add(e);
  }
  final order = [
    for (final id in catalogueOrder)
      if (byExercise.containsKey(id)) id,
    for (final id in byExercise.keys)
      if (!catalogueOrder.contains(id)) id,
  ];
  // An id listed twice in the catalogue gets one section.
  final seen = <String>{};
  return [
    for (final id in order)
      if (seen.add(id)) _section(byExercise[id]!, chartEntries),
  ];
}

HistorySection _section(List<ExerciseEntry> newestFirst, int chartEntries) =>
    HistorySection._(
      exerciseId: newestFirst.first.exerciseId,
      exerciseName: newestFirst.first.exerciseName,
      entries: newestFirst,
      chart: [
        for (final e in newestFirst.take(chartEntries).toList().reversed)
          HistoryChartPoint(
            entryId: e.id,
            startedAt: e.startedAt,
            withoutCue: e.cleanReps,
            total: e.totalReps,
            finished: e.isFinished,
          ),
      ],
    );
