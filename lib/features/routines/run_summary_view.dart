import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/rep_row.dart';
import '../../app/widgets/safety_note.dart';
import '../coaching/coaching_screen.dart' show painNoteText;
import 'run_controller.dart';
import 'run_text.dart';

/// The routine summary (R3, mockup `RoutineSummary.html`): the routine's
/// name and finish date; exercises with sets out of the total, sets and
/// reps; one line per exercise with its rep bar of reps without and with a
/// form cue, or "Skipped"; the most frequent cue (a count only); the stop
/// note; and Done, back to Home.
///
/// Counts only: no grade, score or praise (NF-6).
class RoutineSummaryView extends StatelessWidget {
  const RoutineSummaryView({
    super.key,
    required this.request,
    required this.summary,
    required this.finishedAt,
    required this.endedEarly,
    required this.saveFailed,
    required this.onDone,
  });

  final RoutineRunRequest request;
  final RoutineRunSummary summary;
  final DateTime finishedAt;
  final bool endedEarly;
  final bool saveFailed;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = CoachColors.of(context);
    final serif = SerifText.of(context);
    final scrollActions = actionsScrollWithContent(context);

    final done = PrimaryButton(
      key: const Key('routine-summary-done'),
      label: 'Done',
      onPressed: onDone,
    );
    final cue = summary.mostFrequentCue;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onDone();
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.screen,
              Spacing.l,
              Spacing.screen,
              Spacing.l,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      Text(
                        runEndText(finishedAt, endedEarly: endedEarly),
                        key: const Key('routine-summary-date'),
                        style: text.labelLarge?.copyWith(color: colors.accent),
                      ),
                      ScreenHeading(
                        request.routine.name,
                        style: serif.nameLarge,
                      ),
                      const SizedBox(height: Spacing.l),
                      _Totals(summary: summary),
                      if (saveFailed) ...[
                        const SizedBox(height: Spacing.m),
                        Text(
                          "Part of this routine couldn't be saved, so "
                          'History may not have all of it.',
                          key: const Key('routine-summary-save-failed'),
                          style: text.bodyLarge?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: Spacing.l),
                      for (final (i, s) in summary.steps.indexed)
                        _StepRow(
                          key: ValueKey('routine-summary-step-$i'),
                          name: request.exercises[i].catalogue.name,
                          step: s,
                          perSide:
                              request.exercises[i].catalogue.dosage.perSide,
                          first: i == 0,
                        ),
                      if (cue != null) ...[
                        const SizedBox(height: Spacing.l),
                        Semantics(
                          header: true,
                          child: Text(
                            'Most frequent cue',
                            style: text.titleSmall,
                          ),
                        ),
                        const SizedBox(height: Spacing.xs),
                        Text(
                          _cueText(cue),
                          key: const Key('routine-summary-cue'),
                          style: text.bodyLarge,
                        ),
                      ],
                      const SizedBox(height: Spacing.l),
                      const SafetyNote(
                        key: Key('routine-summary-stop-note'),
                        text: painNoteText,
                      ),
                      if (scrollActions) ...[
                        const SizedBox(height: Spacing.l),
                        done,
                      ],
                    ],
                  ),
                ),
                if (!scrollActions) ...[
                  const SizedBox(height: Spacing.m),
                  done,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _cueText(FrequentCue cue) {
    final exercise = request.exercises
        .firstWhere((e) => e.catalogue.id == cue.exerciseId)
        .exercise;
    final rule = exercise.rules.where((r) => r.id == cue.ruleId).firstOrNull;
    final words = exercise.cues[rule?.cueId] ?? cue.ruleId;
    return frequentCueText(words, cue.reps, exercise.name);
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.summary});

  final RoutineRunSummary summary;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        '${summary.exercisesWithSets} / ${summary.totalExercises}',
        'exercises',
        '${summary.exercisesWithSets} of ${summary.totalExercises} exercises',
      ),
      ('${summary.sets}', summary.sets == 1 ? 'set' : 'sets', null),
      ('${summary.reps}', summary.reps == 1 ? 'rep' : 'reps', null),
    ];
    return Container(
      decoration: BoxDecoration(
        color: CoachColors.of(context).accentTint,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      padding: const EdgeInsets.all(Spacing.screen),
      child: Wrap(
        key: const Key('routine-summary-totals'),
        alignment: WrapAlignment.spaceBetween,
        spacing: Spacing.l,
        runSpacing: Spacing.m,
        children: [
          for (final (value, label, spoken) in items)
            _Total(value: value, label: label, spoken: spoken),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.value, required this.label, this.spoken});

  final String value;
  final String label;
  final String? spoken;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = CoachColors.of(context);
    return Semantics(
      container: true,
      label: spoken ?? '$value $label',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: text.headlineMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              label,
              style: text.bodyMedium?.copyWith(color: colors.inkSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// One exercise of the summary: name, its line and, for reps, the rep bar.
/// At large text the bar goes under the text rather than beside it.
class _StepRow extends StatelessWidget {
  const _StepRow({
    super.key,
    required this.name,
    required this.step,
    required this.perSide,
    required this.first,
  });

  final String name;
  final StepSummary step;
  final bool perSide;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = CoachColors.of(context);
    final stacked = actionsScrollWithContent(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: text.titleMedium),
        const SizedBox(height: Spacing.xs),
        Text(
          stepLineText(step, perSide: perSide),
          style: text.bodyMedium?.copyWith(color: colors.inkSecondary),
        ),
      ],
    );
    final bar = step.reps > 0
        ? RepBar(withoutCue: step.withoutCue, withCue: step.withCue)
        : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(top: BorderSide(color: colors.dividerStrong)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.m),
        child: stacked || bar == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  words,
                  if (bar != null) ...[const SizedBox(height: Spacing.s), bar],
                ],
              )
            : Row(
                children: [
                  Expanded(child: words),
                  const SizedBox(width: Spacing.m),
                  SizedBox(width: 88, child: bar),
                ],
              ),
      ),
    );
  }
}
