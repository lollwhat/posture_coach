import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/rep_row.dart';
import '../../app/widgets/safety_note.dart';
import '../coaching/coaching_screen.dart' show painNoteText;
import '../coaching/set_cue_reminder.dart' show focusCueText;
import 'run_controller.dart';
import 'run_text.dart';

/// Saved work and one existing form cue for next time (R3, D44).
/// Partial sets count as saved, never as completed targets.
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
    final focus = cue == null ? null : _focus(cue);
    final completed =
        !endedEarly &&
        !saveFailed &&
        summary.sets > 0 &&
        summary.steps.every(
          (step) => step.result == StepResult.done && step.sets > 0,
        );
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
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          runEndText(finishedAt, endedEarly: endedEarly),
                          key: const Key('routine-summary-date'),
                          style: text.labelLarge?.copyWith(
                            color: colors.accent,
                          ),
                        ),
                        ScreenHeading(
                          request.routine.name,
                          style: serif.nameLarge,
                        ),
                        const SizedBox(height: Spacing.l),
                        _Totals(summary: summary, completed: completed),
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
                        if (focus != null) ...[
                          focus,
                          const SizedBox(height: Spacing.l),
                        ],
                        Semantics(
                          container: true,
                          header: true,
                          child: Text(
                            'By exercise',
                            style: text.titleSmall?.copyWith(
                              color: colors.accent,
                            ),
                          ),
                        ),
                        for (final (i, s) in summary.steps.indexed)
                          _StepRow(
                            key: ValueKey('routine-summary-step-$i'),
                            name: request.exercises[i].catalogue.name,
                            step: s,
                            perSide:
                                request.exercises[i].catalogue.dosage.perSide,
                            first: i == 0,
                          ),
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

  Widget? _focus(FrequentCue cue) {
    final exercise = request.exercises
        .firstWhere((e) => e.catalogue.id == cue.exerciseId)
        .exercise;
    final rule = exercise.rules.where((r) => r.id == cue.ruleId).firstOrNull;
    if (rule == null) return null;
    final words = focusCueText(exercise, rule);
    if (words == null) return null;
    return _Focus(words: words, exercise: exercise.name, reps: cue.reps);
  }
}

class _Focus extends StatelessWidget {
  const _Focus({
    required this.words,
    required this.exercise,
    required this.reps,
  });

  final String words;
  final String exercise;
  final int reps;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.accentTint,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      padding: const EdgeInsets.all(Spacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(
              'Focus for next time',
              style: text.titleSmall?.copyWith(color: colors.accent),
            ),
          ),
          const SizedBox(height: Spacing.s),
          Text(words, style: text.titleLarge),
          const SizedBox(height: Spacing.s),
          Text(
            "Most frequent cue on ${countText(reps, 'rep')} of $exercise",
            key: const Key('routine-summary-cue'),
            style: text.bodyMedium?.copyWith(color: colors.inkSecondary),
          ),
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.summary, required this.completed});

  final RoutineRunSummary summary;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = CoachColors.of(context);
    final reps = summary.reps;
    final sets = summary.sets;
    final exercises = summary.exercisesWithSets;
    final total = summary.totalExercises;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // Keep this mounted when scrolling. Only the initial build moves, and
    // the actual counts and their spoken labels are available immediately.
    return TweenAnimationBuilder<double>(
      duration: Motion.expand,
      curve: Motion.expandCurve,
      tween: Tween(begin: completed && !reduceMotion ? Spacing.s : 0, end: 0),
      builder: (_, offset, child) => Transform.translate(
        key: const Key('routine-summary-arrival'),
        offset: Offset(0, reduceMotion ? 0 : offset),
        child: child,
      ),
      child: Wrap(
        key: const Key('routine-summary-totals'),
        alignment: WrapAlignment.spaceBetween,
        spacing: Spacing.m,
        runSpacing: Spacing.s,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [
          for (final (value, label, spoken, primary) in [
            ('$reps', reps == 1 ? 'tracked rep' : 'tracked reps', null, true),
            ('$sets', sets == 1 ? 'saved set' : 'saved sets', null, false),
            (
              '$exercises / $total',
              'exercises',
              '$exercises of $total exercises with saved sets',
              false,
            ),
          ])
            Semantics(
              container: true,
              label: spoken ?? '$value $label',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: (primary ? text.displaySmall : text.headlineSmall)
                        ?.copyWith(
                          color: primary ? colors.accent : null,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  Text(
                    label,
                    style: text.bodyMedium?.copyWith(
                      color: colors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One exercise of the summary: name, its line and, for reps, the rep bar.
/// Keep the full width for the dose and side information.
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
    final nameText = Text(name, style: text.titleMedium);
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stacked || bar == null)
              nameText
            else
              Row(
                children: [
                  Expanded(child: nameText),
                  const SizedBox(width: Spacing.m),
                  SizedBox(width: 88, child: bar),
                ],
              ),
            const SizedBox(height: Spacing.xs),
            if (step.result == StepResult.partlyDone && step.sets > 0)
              Text('Partly done', style: text.labelLarge),
            Text(
              stepLineText(step, perSide: perSide),
              style: text.bodyMedium?.copyWith(color: colors.inkSecondary),
            ),
            if (stacked && bar != null) ...[
              const SizedBox(height: Spacing.s),
              bar,
            ],
          ],
        ),
      ),
    );
  }
}
