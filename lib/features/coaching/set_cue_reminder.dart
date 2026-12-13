import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../app/widgets/rep_row.dart';
import 'coaching_controller.dart' show withoutAttentionWord;

/// A reminder concerns a future rep. Use the catalogue's short correction
/// without the live attention prompt. Keep any comfort qualification.
String? focusCueText(ExerciseDefinition exercise, FormRule rule) {
  final repeat = exercise.cues[rule.repeatCueId]?.trim();
  final words = repeat != null && repeat.isNotEmpty
      ? repeat
      : exercise.cues[rule.cueId]?.trim();
  if (words == null || words.isEmpty) return null;
  return withoutAttentionWord(words);
}

/// Several form rules can share the same correction. Count it once per rep.
Set<String> focusCuesForRep(RepResult rep, Map<String, String> cuesByRule) => {
  for (final id in rep.flaggedRules) ?cuesByRule[id],
};

/// Selects a display cue from the completed set's recorded flags. Each cue
/// counts at most once per rep, even when several flags map to its wording.
/// Ties follow the exercise's catalogue rule order.
({String cue, String occurrences})? nextSetCue(
  Map<String, String> cuesByRule,
  List<(Side?, ExerciseSummary)> sides,
) {
  final repsByCue = <String, Map<Side?, List<int>>>{};
  for (final (side, summary) in sides) {
    if (summary.isHold) continue;
    for (final rep in summary.reps) {
      for (final cue in focusCuesForRep(rep, cuesByRule)) {
        final bySide = repsByCue.putIfAbsent(cue, () => {});
        bySide.putIfAbsent(side, () => []).add(rep.number);
      }
    }
  }

  String? selected;
  var most = 0;
  for (final cue in cuesByRule.values.toSet()) {
    final bySide = repsByCue[cue];
    if (bySide == null) continue;
    final count = bySide.values.fold(0, (total, reps) => total + reps.length);
    if (count > most) {
      selected = cue;
      most = count;
    }
  }
  if (selected == null) return null;

  final locations = [
    for (final MapEntry(key: side, value: reps) in repsByCue[selected]!.entries)
      side == null
          ? joinNumbers(reps)
          : '${joinNumbers(reps)} on the ${side.name}',
  ].join(', ');
  return (
    cue: selected,
    occurrences: 'On $most ${most == 1 ? 'rep' : 'reps'} ($locations)',
  );
}

class SetCueReminder extends StatelessWidget {
  const SetCueReminder({
    super.key,
    required this.cue,
    required this.occurrences,
  });

  final String cue;
  final String occurrences;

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
              Semantics(
                header: true,
                child: Text(
                  'For the next set',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: Spacing.xs),
              Text(cue, style: theme.textTheme.titleMedium),
              const SizedBox(height: Spacing.xs),
              Text(occurrences, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}
