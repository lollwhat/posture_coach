import 'package:coach_core/coach_core.dart';

import 'history_text.dart';

/// Use the same newest entries as the chart. Each rule gets one vote per
/// entry across all sets and coached sides. Ties keep the first rule seen
/// in newest-first order. Never pool unrelated rules under "Form cue".
String? recurringCueText(HistorySection section, ExerciseTable? table) {
  if (table == null) return null;
  final counts = <String, int>{};
  var tracked = 0;
  for (final entry in section.entries.take(section.chart.length)) {
    final reps = entry.sets.expand((set) => set.allReps);
    if (reps.isEmpty) continue;
    tracked++;
    for (final id in reps.expand((rep) => rep.flaggedRules).toSet()) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
  }
  var most = 1;
  String? cue;
  for (final item in counts.entries) {
    if (item.value <= most) continue;
    final label = table.historyLabelFor(section.exerciseId, item.key).trim();
    if (label.isEmpty || label == fallbackHistoryLabel) continue;
    most = item.value;
    cue = label;
  }
  return cue == null
      ? null
      : '$cue in $most of $tracked entries with tracked reps';
}

/// Show actual totals even when the two entries used different doses.
String trendCountText(ExerciseEntry entry) {
  final holds = entry.sets.where((set) => set.isHold);
  return [
    if (entry.totalReps > 0)
      '${entry.cleanReps} of ${entry.totalReps} tracked ${entry.totalReps == 1 ? 'rep' : 'reps'} without a form cue'
    else if (holds.isEmpty)
      'No tracked reps',
    if (holds.isNotEmpty)
      'Held for ${clockText(holds.fold(Duration.zero, (time, set) => time + set.allHeld))}',
  ].join(' · ');
}
