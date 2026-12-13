import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import 'set_cue_reminder.dart';

/// A set's camera-tracked results by coached side (null for a bilateral
/// movement tracked as a whole). Self-reported sides have no result here.
typedef TrackedSet = List<(Side?, ExerciseSummary)>;

typedef SetRepCounts = ({int withoutCue, int total, int focusOccurrences});

typedef SideComparison = ({
  Side? side,
  SetRepCounts previous,
  SetRepCounts current,
  String? previousFocus,
});

List<SideComparison> compareSets(
  TrackedSet? previous,
  TrackedSet current,
  Map<String, String> focusByRule,
) {
  if (previous == null) return const [];
  final priorFocus = nextSetCue(focusByRule, previous)?.cue;
  final previousBySide = {for (final (side, result) in previous) side: result};

  SetRepCounts counts(ExerciseSummary result) => (
    withoutCue: result.reps.where((rep) => !rep.flagged).length,
    total: result.repCount,
    focusOccurrences: priorFocus == null
        ? 0
        : result.reps.where((rep) {
            return focusCuesForRep(rep, focusByRule).contains(priorFocus);
          }).length,
  );

  final comparisons = <SideComparison>[];
  for (final (side, now) in current) {
    final before = previousBySide[side];
    if (before == null ||
        before.exerciseId != now.exerciseId ||
        before.isHold ||
        now.isHold ||
        before.repCount == 0 ||
        now.repCount == 0) {
      continue;
    }
    final priorCounts = counts(before);
    comparisons.add((
      side: side,
      previous: priorCounts,
      current: counts(now),
      previousFocus: priorCounts.focusOccurrences > 0 ? priorFocus : null,
    ));
  }
  return comparisons;
}

class SetComparison extends StatelessWidget {
  const SetComparison({
    super.key,
    required this.setNumber,
    required this.comparisons,
  });

  final int setNumber;
  final List<SideComparison> comparisons;

  String _counts(int count, int total) =>
      '$count of $total ${total == 1 ? 'rep' : 'reps'}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(Radii.row),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, comparison) in comparisons.indexed) ...[
                if (index > 0) const SizedBox(height: Spacing.m),
                if (comparison.side case final side?)
                  Text(
                    side == Side.left
                        ? 'Tracked left side'
                        : 'Tracked right side',
                    style: theme.textTheme.labelLarge,
                  ),
                Semantics(
                  header: true,
                  child: Text(
                    'Reps without a form cue',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                for (final (number, counts) in [
                  (setNumber - 1, comparison.previous),
                  (setNumber, comparison.current),
                ])
                  Text(
                    'Set $number, ${_counts(counts.withoutCue, counts.total)}',
                    style: theme.textTheme.bodyMedium,
                  ),
                if (comparison.previousFocus case final cue?) ...[
                  const SizedBox(height: Spacing.s),
                  Semantics(
                    header: true,
                    child: Text(
                      'Previous focus',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(cue, style: theme.textTheme.bodyMedium),
                  for (final (number, counts) in [
                    (setNumber - 1, comparison.previous),
                    (setNumber, comparison.current),
                  ])
                    Text(
                      'Set $number, cue on '
                      '${_counts(counts.focusOccurrences, counts.total)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
