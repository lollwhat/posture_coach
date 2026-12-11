import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/rep_row.dart';
import '../../app/widgets/states.dart';
import '../exercise/dose_text.dart';
import '../home/home_content.dart';
import 'history_empty.dart';
import 'history_providers.dart';
import 'history_text.dart';
import 'routine_run_repository.dart';

/// History's Routines view (R5, RO-6, `History.html`): every routine or
/// preset run that is over and has at least one saved set
/// ([shownInHistory]; developer's decision, 9 Dec, and D57: a single
/// exercise is in the Exercises view only), grouped by week ("This week",
/// "Last week", then one group per earlier week), newest first. Each run
/// is a row with its name, its day and how it went; expanding it lists its
/// steps with their dose and rep bar, or why there is none. A one-step
/// routine's row gives its reps instead of a step count.
///
/// A run still in progress is left out: History cannot be opened during a
/// run, and an app closed mid-run closes it as unfinished on the next
/// start. Counts only, never a grade (NF-6, D44).
class RoutinesHistory extends ConsumerWidget {
  const RoutinesHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final catalogue = switch (ref.watch(homeContentGateProvider).value) {
      HomeContentReady(:final content) => content.catalogue,
      _ => null,
    };
    return switch (ref.watch(storedRunsProvider)) {
      AsyncData(:final value) => _runs(context, value, now, catalogue),
      AsyncError() => ErrorState(
        key: const ValueKey('runs_error'),
        message: "Your history couldn't be read.",
        onRetry: () => ref.invalidate(storedRunsProvider),
      ),
      _ => const LoadingState(label: 'Loading your history'),
    };
  }

  Widget _runs(
    BuildContext context,
    List<StoredRun> all,
    DateTime now,
    ExerciseCatalogue? catalogue,
  ) {
    final runs = [
      for (final r in all)
        if (shownInHistory(r)) r,
    ];
    if (runs.isEmpty) {
      return const HistoryEmptyState(
        key: ValueKey('runs_empty'),
        message: routinesEmptyText,
      );
    }
    final text = Theme.of(context).textTheme;
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final week in groupByWeek(now, runs, (r) => r.startedAt)) ...[
          Padding(
            padding: const EdgeInsets.only(top: Spacing.xl, bottom: Spacing.m),
            child: Semantics(
              header: true,
              child: Text(
                weekHeadingText(
                  thisWeek: week.kind == WeekKind.thisWeek,
                  lastWeek: week.kind == WeekKind.lastWeek,
                  monday: week.monday,
                  sunday: week.sunday,
                  now: now,
                ),
                key: ValueKey('week_${week.monday.toIso8601String()}'),
                style: text.bodySmall?.copyWith(color: secondary),
              ),
            ),
          ),
          for (final (i, run) in week.items.indexed) ...[
            if (i > 0) const SizedBox(height: Spacing.s),
            RunHistoryTile(
              key: PageStorageKey('run_${run.id}'),
              run: run,
              catalogue: catalogue,
            ),
          ],
        ],
      ],
    );
  }
}

/// One run: a grey row that expands to its steps (R5). The header is one
/// button that screen readers announce as expanded or collapsed. Runs start
/// collapsed; the state survives scrolling out of the list.
class RunHistoryTile extends StatefulWidget {
  const RunHistoryTile({super.key, required this.run, this.catalogue});

  final StoredRun run;

  /// Names and per-side flags of the exercises; null while it loads.
  final ExerciseCatalogue? catalogue;

  @override
  State<RunHistoryTile> createState() => _RunHistoryTileState();
}

class _RunHistoryTileState extends State<RunHistoryTile> {
  late bool _expanded =
      PageStorage.maybeOf(context)?.readState(context) as bool? ?? false;

  void _toggle() {
    setState(() => _expanded = !_expanded);
    PageStorage.maybeOf(context)?.writeState(context, _expanded);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CoachColors.of(context);
    final serif = SerifText.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;
    final run = widget.run;
    final summaries = runStepSummaries(run);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final header = Semantics(
      button: true,
      expanded: _expanded,
      child: InkWell(
        key: ValueKey('run_header_${run.id}'),
        onTap: _toggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              Spacing.m,
              Spacing.m,
              Spacing.m,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(run.routineName, style: serif.item),
                      const SizedBox(height: 2),
                      Text(
                        runLineText(run, summaries),
                        key: ValueKey('run_line_${run.id}'),
                        semanticsLabel: spokenLine(runLineText(run, summaries)),
                        // Secondary, not muted: muted is below 4.5:1 on
                        // the grey row.
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Spacing.m),
                ExcludeSemantics(
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: _expanded ? theme.colorScheme.surface : null,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.line),
                    ),
                    child: Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      size: Sizes.icon,
                      color: secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Material(
      key: ValueKey('run_${run.id}'),
      color: colors.row,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_expanded ? Radii.card : Radii.row),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          AnimatedSize(
            duration: reduceMotion ? Duration.zero : Motion.expand,
            curve: Motion.expandCurve,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Spacing.l,
                      0,
                      Spacing.l,
                      Spacing.l,
                    ),
                    // White inset: the rep bar's amber outline reaches 3:1
                    // on white, not on the grey row (U1).
                    child: DecoratedBox(
                      key: ValueKey('run_steps_${run.id}'),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(Radii.tile),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Spacing.m,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, s) in summaries.indexed)
                              _StepRow(
                                key: ValueKey('run_${run.id}_step_$i'),
                                name: _nameOf(s),
                                summary: s,
                                perSide: _perSide(s.step.exerciseId),
                                first: i == 0,
                              ),
                          ],
                        ),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  String _nameOf(StepSummary s) =>
      widget.catalogue?.exercises[s.step.exerciseId]?.name ??
      s.entry?.exerciseName ??
      'Exercise';

  bool _perSide(String exerciseId) =>
      widget.catalogue?.exercises[exerciseId]?.dosage.perSide ?? false;
}

/// One step of an expanded run: its name and line, and for reps the rep
/// bar beside it; at large text the bar goes under the text.
class _StepRow extends StatelessWidget {
  const _StepRow({
    super.key,
    required this.name,
    required this.summary,
    required this.perSide,
    required this.first,
  });

  final String name;
  final StepSummary summary;
  final bool perSide;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CoachColors.of(context);
    final stacked = actionsScrollWithContent(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: SerifText.of(context).itemSmall),
        const SizedBox(height: 2),
        Text(
          historyStepLineText(summary, perSide: perSide),
          semanticsLabel: spokenLine(
            historyStepLineText(summary, perSide: perSide),
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    final bar = summary.reps > 0 && !summary.isHold
        ? RepBar(withoutCue: summary.withoutCue, withCue: summary.withCue)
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

/// [run]'s steps as the routine summary counts them (R3): each with its
/// dose, result and stored entry. A step with no outcome yet (only in a
/// run still in progress) reads as not reached.
List<StepSummary> runStepSummaries(StoredRun run) => [
  for (final s in run.steps)
    StepSummary(
      step: s.step,
      result: s.outcome?.result ?? StepResult.notReached,
      entry: s.entry,
    ),
];

/// Runs without a saved set are not listed ([shownInHistory]), so the list
/// no longer reaches a one-step run's "skipped", "not started" or "ended
/// before a set was saved", nor "0 of N done". They are kept on purpose:
/// the line stays right for any run it is given.
///
/// A run's line under its name (R5, `History.html`): its day, then for a
/// routine "3 of 4 done, 1 skipped", "ended early, 2 of 3 done" or
/// "unfinished, 1 of 3 done" ("done" counts steps with stored sets, as the
/// routine summary does). A one-step run (a single exercise) gives its
/// reps instead: "Mon 7 Dec · 10 of 10 reps without a form cue". Counts
/// only (NF-6).
String runLineText(StoredRun run, List<StepSummary> steps) {
  final status = switch (run.status) {
    RunStatus.endedEarly => 'ended early, ',
    RunStatus.unfinished => 'unfinished, ',
    RunStatus.finished || RunStatus.inProgress => '',
  };
  final String what;
  if (steps.length == 1) {
    final s = steps.single;
    what = switch (s.result) {
      StepResult.skipped => 'skipped',
      StepResult.notReached => 'not started',
      _ when s.sets == 0 => 'ended before a set was saved',
      _ when s.isHold && s.sets > 0 => 'held ${clockText(s.held)}',
      _ => repsWithoutCueText(s.withoutCue, s.reps),
    };
  } else {
    final tally = RunTally.of(steps);
    final skipped = tally.skipped == 0 ? '' : ', ${tally.skipped} skipped';
    what = '${tally.withSets} of ${tally.total} done$skipped';
  }
  return '${dayText(run.startedAt)} · $status$what';
}

/// [line] for screen readers: a comma for each " · ", which a screen
/// reader would read out (R4's note on the "Last time" line).
String spokenLine(String line) => line.replaceAll(' · ', ', ');

/// One step's line in an expanded run (R5): its dose and what was done,
/// "2 × 12 · 22 of 24 reps without a form cue", "1 of 2 sets · 9 of 10
/// reps without a form cue", "1 × 20 s hold · held 0:20", for a per-side
/// exercise "1 × 10 each side · left 8 of 10 reps without a form cue"
/// (the camera's side, D29) or, with both sides coached (R6), "1 × 10 each
/// side · 18 of 20 reps without a form cue, left and right sides" (no
/// side named if only some sets have their right side); or why
/// nothing was: "Skipped", "Not reached",
/// "Ended before a set was saved". Counts only (NF-6).
String historyStepLineText(StepSummary s, {required bool perSide}) {
  switch (s.result) {
    case StepResult.skipped:
      return 'Skipped';
    case StepResult.notReached:
      return 'Not reached';
    case StepResult.done || StepResult.partlyDone:
      break;
  }
  final entry = s.entry;
  if (entry == null || entry.sets.isEmpty) {
    return 'Ended before a set was saved';
  }
  final dose = s.step.dose;
  final sets = entry.sets.length == dose.sets
      ? doseText(dose, perSide: perSide)
      : '${entry.sets.length} of ${dose.sets} sets';
  // Both sides coached on every set (R6): the counts are of both. With the
  // right side on some sets only, no side is named, as for sets that
  // tracked different sides.
  final twoSided = entry.sets.map((set) => set.secondSide != null).toSet();
  final both = perSide && twoSided.length == 1 && twoSided.single
      ? ', left and right sides'
      : '';
  if (s.isHold) return '$sets · held ${clockText(s.held)}$both';
  final reps = repsWithoutCueText(s.withoutCue, s.reps);
  if (!perSide || both.isNotEmpty) return '$sets · $reps$both';
  final sides = {for (final set in entry.sets) set.coachedSide};
  final side = twoSided.length == 1 && sides.length == 1 && sides.single != null
      ? '${sides.single!.name} '
      : '';
  return '$sets · $side$reps';
}
