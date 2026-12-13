import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/choice_group.dart' show Choice;
import '../../app/widgets/history_chart.dart';
import '../../app/widgets/rep_row.dart';
import '../../app/widgets/segmented_toggle.dart';
import '../../app/widgets/states.dart';
import '../coaching/coaching_providers.dart' show exerciseTableProvider;
import '../home/home_content.dart';
import 'exercise_trend.dart';
import 'history_empty.dart';
import 'history_providers.dart';
import 'history_text.dart';
import 'history_view.dart';
import 'routine_run_repository.dart';
import 'routines_history.dart';

/// History (RO-6, R5, `History.html`): a Routines / Exercises toggle that
/// remembers the last choice ([historyViewProvider]), the chosen view and
/// a legend for the rep bars and rows. Both views read the same stored
/// runs: Routines lists the runs ([RoutinesHistory]); Exercises lists each
/// exercise's entries (M10, HE-1). An empty view offers Browse exercises
/// ([HistoryEmptyState]). "Delete all my data" (HE-3) is on About since
/// D62. About is reached from Home only (developer's decision, M10).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    // Until the stored choice is read (or if it cannot be), Routines.
    final view =
        ref.watch(historyViewProvider).asData?.value ?? HistoryView.routines;
    final hasData = switch (view) {
      HistoryView.routines => ref.watch(
        storedRunsProvider.select(
          (r) => r.asData?.value.any(shownInHistory) ?? false,
        ),
      ),
      HistoryView.exercises => ref.watch(
        exerciseEntriesProvider.select(
          (e) => e.asData?.value.isNotEmpty ?? false,
        ),
      ),
    };
    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const ValueKey('history_list'),
          padding: const EdgeInsets.fromLTRB(
            Spacing.screen,
            Spacing.l,
            Spacing.screen,
            Spacing.xl,
          ),
          children: [
            ScreenHeading('History', style: text.headlineMedium),
            const SizedBox(height: Spacing.l),
            SegmentedToggle<HistoryView>(
              key: const ValueKey('history_toggle'),
              semanticsLabel: 'Show',
              segments: const [
                Choice(HistoryView.routines, 'Routines'),
                Choice(HistoryView.exercises, 'Exercises'),
              ],
              selected: view,
              onSelected: (v) =>
                  ref.read(historyViewProvider.notifier).select(v),
            ),
            if (view == HistoryView.routines && hasData)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => ref
                      .read(historyViewProvider.notifier)
                      .select(HistoryView.exercises),
                  icon: const Icon(Icons.bar_chart_rounded),
                  label: const Text('View exercise trends'),
                ),
              ),
            switch (view) {
              HistoryView.routines => const RoutinesHistory(),
              HistoryView.exercises => const Padding(
                padding: EdgeInsets.only(top: Spacing.xl),
                child: _ExercisesHistory(),
              ),
            },
            if (hasData) ...[
              const SizedBox(height: Spacing.l),
              const RepLegend(key: ValueKey('rep_legend')),
            ],
          ],
        ),
      ),
    );
  }
}

/// The key to the rep bars and rep rows (R5): a solid blue swatch for reps
/// without a form cue, a dashed amber one for reps with one. Neither means
/// good or bad (NF-6). On the white page, where the amber outline reaches
/// 3:1. Read as its two labels.
class RepLegend extends StatelessWidget {
  const RepLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    Widget item(bool cued, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            width: 12,
            child: RepBar(
              key: ValueKey('legend_${cued ? 'with' : 'without'}_cue'),
              withoutCue: cued ? 0 : 1,
              withCue: cued ? 1 : 0,
            ),
          ),
        ),
        const SizedBox(width: Spacing.s),
        Flexible(child: Text(label, style: small)),
      ],
    );
    return Wrap(
      spacing: Spacing.l,
      runSpacing: Spacing.xs,
      children: [
        item(false, 'Without a form cue'),
        item(true, 'With a form cue'),
      ],
    );
  }
}

/// History's Exercises view (M10, HE-1), restyled for D54 (R5): one
/// section per exercise that has entries, in home-catalogue order, each
/// with a small chart of reps without a form cue out of all reps over its
/// last [historyChartEntries] entries, then its entries newest first.
///
/// Unfinished entries (a run left during the rest or set 2, or the app
/// closed before the final summary was left) are listed with a note and
/// counted in the chart: their reps were done (developer's decision, M10).
class _ExercisesHistory extends ConsumerWidget {
  const _ExercisesHistory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(exerciseEntriesProvider);
    final table = ref.watch(exerciseTableProvider).value;
    final order = switch (ref.watch(homeContentGateProvider).value) {
      HomeContentReady(:final content) => [
        for (final part in content.home.bodyParts) ...part.exerciseIds,
      ],
      // Without the catalogue, sections follow their newest entry.
      _ => const <String>[],
    };
    return switch (history) {
      AsyncData(:final value) when value.isEmpty => const HistoryEmptyState(
        key: ValueKey('history_empty'),
        message: exercisesEmptyText,
      ),
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final section in historySections(value, order))
            _SectionView(section: section, table: table),
        ],
      ),
      AsyncError() => ErrorState(
        message: "Your history couldn't be read.",
        onRetry: () => ref.invalidate(exerciseEntriesProvider),
      ),
      _ => const LoadingState(label: 'Loading your history'),
    };
  }
}

/// A grey panel (D54) with an optional white inset below its own lines.
/// Rep rows, rep bars and the chart sit on the white inset: the amber
/// dashed line is below 3:1 on the grey (U1).
class _Panel extends StatelessWidget {
  const _Panel({super.key, this.lines = const [], required this.inset});

  final List<Widget> lines;
  final Widget inset;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.m),
      padding: const EdgeInsets.all(Spacing.l),
      decoration: BoxDecoration(
        color: lines.isEmpty ? colors.accentTint : colors.row,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...lines,
          if (lines.isNotEmpty) const SizedBox(height: Spacing.m),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(Radii.tile),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: inset,
            ),
          ),
        ],
      ),
    );
  }
}

/// One exercise: its name, its chart, then its entries newest first.
class _SectionView extends StatelessWidget {
  const _SectionView({required this.section, this.table});

  final HistorySection section;
  final ExerciseTable? table;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: ValueKey('history_section_${section.exerciseId}'),
      padding: const EdgeInsets.only(bottom: Spacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              section.exerciseName,
              style: SerifText.of(context).nameSmall,
            ),
          ),
          const SizedBox(height: Spacing.m),
          _Panel(
            inset: _ExerciseTrend(section: section, table: table),
          ),
          for (final e in section.entries) _EntryCard(entry: e, table: table),
        ],
      ),
    );
  }
}

class _ExerciseTrend extends StatelessWidget {
  const _ExerciseTrend({required this.section, this.table});

  final HistorySection section;
  final ExerciseTable? table;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final points = section.chart;
    final cue = recurringCueText(section, table);
    final first = points.first.startedAt.toLocal();
    final last = points.last.startedAt.toLocal();
    String date(DateTime t) => first.year == last.year
        ? shortDateText(t)
        : '${shortDateText(t)} ${t.year}';
    final range = DateUtils.isSameDay(first, last)
        ? date(first)
        : '${date(first)} – ${date(last)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (points.any((point) => point.total > 0)) ...[
          if (points.length > 1) ...[
            ExcludeSemantics(
              child: Text(
                'Last ${points.length} entries · oldest first\n$range',
                style: text.bodySmall,
              ),
            ),
            const SizedBox(height: Spacing.m),
          ],
          HistoryChart(
            key: ValueKey('history_chart_${section.exerciseId}'),
            points: points,
            semanticsLabel: chartSemantics(points),
          ),
          const SizedBox(height: Spacing.m),
        ],
        for (final (i, entry) in section.entries.take(2).indexed)
          Semantics(
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (i > 0) const SizedBox(height: Spacing.m),
                Text(
                  "${i == 0 ? 'Latest' : 'Previous'} · ${date(entry.startedAt.toLocal())}, ${timeText(entry.startedAt)}"
                  "${entry.isFinished ? '' : ' · Unfinished'}",
                  style: text.titleSmall,
                ),
                Text(trendCountText(entry), style: text.bodySmall),
              ],
            ),
          ),
        if (cue != null) ...[
          const SizedBox(height: Spacing.m),
          Text('Recurring cue', style: text.titleSmall),
          Text(cue, style: text.bodySmall),
        ],
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry, this.table});

  final ExerciseEntry entry;

  /// The exercise data that gives the rule labels; null while it loads.
  final ExerciseTable? table;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Secondary, not muted: muted is below 4.5:1 on the grey panel.
    final small = text.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final numbered = entry.sets.length > 1;
    return _Panel(
      key: ValueKey('entry_${entry.id}'),
      lines: [
        Text(dateText(entry.startedAt), style: text.titleSmall),
        const SizedBox(height: Spacing.xs),
        Text(
          setsDoneText(entry.sets.length),
          key: ValueKey('sets_done_${entry.id}'),
          style: small,
        ),
        if (!entry.isFinished)
          Text(
            unfinishedText,
            key: ValueKey('unfinished_${entry.id}'),
            style: small,
          ),
        if (entry.feelRating case final rating?)
          Text(
            'How it felt: ${feelRatingText(rating)}',
            key: ValueKey('feel_${entry.id}'),
            style: small,
          ),
      ],
      inset: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, set) in entry.sets.indexed)
            _SetView(
              set: set,
              title: numbered ? 'Set ${i + 1}' : null,
              table: table,
              first: i == 0,
            ),
        ],
      ),
    );
  }
}

/// One set: reps or hold time, the rep row with its total line and cued
/// reps (D44), and for a per-side set the self-reported side (D29). A set
/// coached on both sides (R6) shows each side in turn, left then right,
/// with its own rep row, as the set summary does.
class _SetView extends StatelessWidget {
  const _SetView({
    required this.set,
    this.title,
    this.table,
    required this.first,
  });

  final CompletedSet set;
  final String? title;
  final ExerciseTable? table;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final other = historyOtherSideText(set);
    final sides = [set, ?set.secondSide];
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : Spacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, side) in sides.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : Spacing.s),
              child: _SideView(
                side: side,
                title: i == 0 ? title : null,
                table: table,
              ),
            ),
          if (other != null) Text(other),
        ],
      ),
    );
  }
}

/// One coached side of a set (the whole set, unless it is per side): its
/// reps or hold time and its rep row.
class _SideView extends StatelessWidget {
  const _SideView({required this.side, this.title, this.table});

  final CompletedSet side;
  final String? title;
  final ExerciseTable? table;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final row = RepRow.of(
      side.reps,
      (ruleId) =>
          table?.historyLabelFor(side.exerciseId, ruleId) ??
          fallbackHistoryLabel,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title == null
              ? completedSetText(side)
              : '$title: ${completedSetText(side)}',
        ),
        if (!side.isHold && row.total > 0) ...[
          const SizedBox(height: Spacing.xs),
          RepRowView(row: row),
          const SizedBox(height: Spacing.xs),
          Text(repRowTotalText(row), style: small),
          for (final cued in row.cued) Text(cuedRepsText(cued), style: small),
        ],
      ],
    );
  }
}

/// Shown on an entry whose run ended before its final summary was left
/// (developer's decision, M10).
const unfinishedText = 'Ended before the end of the run';
const _unfinishedLower = 'ended before the end of the run';

/// "1 set", "2 sets".
String setsDoneText(int n) => '$n ${n == 1 ? 'set' : 'sets'}';

/// The chart as one text for screen readers: every bar, oldest first, as
/// counts only. E.g. "Last 2 runs, oldest first. Mon 30 Nov 2026, 09:00: 8
/// of 10 reps without a form cue. Tue 1 Dec 2026, 18:30: 10 of 10 reps
/// without a form cue, ended before the end of the run."
String chartSemantics(List<HistoryChartPoint> points) {
  final n = points.length;
  final head = n == 1 ? 'Last run.' : 'Last $n runs, oldest first.';
  return [
    head,
    for (final p in points)
      '${dateText(p.startedAt)}: '
          '${repsWithoutCueText(p.withoutCue, p.total)}'
          '${p.finished ? '' : ', $_unfinishedLower'}.',
  ].join(' ');
}

/// The answers to "How did that feel?" as history shows them (D30).
String feelRatingText(FeelRating rating) => switch (rating) {
  FeelRating.tooEasy => 'Too easy',
  FeelRating.aboutRight => 'About right',
  FeelRating.tooHard => 'Too hard',
};

/// What one coached set did: "8 reps" or "held for 0:20" (FC-7). Form cues
/// are shown by the rep row under it (D44), not here.
String setText(ExerciseSummary s) {
  if (s.isHold) {
    final t = s.held.inSeconds;
    return 'held for ${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
  }
  return '${s.repCount} ${s.repCount == 1 ? 'rep' : 'reps'}';
}

/// [set] as history shows it: "8 reps", or for a per-side exercise the
/// tracked side, "Left side 8 reps (tracked)" (D29). The first side only:
/// a set's second coached side (R6) is a [CompletedSet] of its own, shown
/// the same way. The self-reported side is [historyOtherSideText].
String completedSetText(CompletedSet set) {
  final coached = set.coachedSide ?? set.selfReported?.side.other;
  if (coached == null) return setText(set.summary);
  return '${_cap(coached.name)} side ${setText(set.summary)} (tracked)';
}

/// The self-reported side of a per-side set (D29): "Right side done, not
/// tracked", "Right side skipped", or "Right side not recorded" when it was
/// never answered (the app closed first). Skip is stored since M10, so a
/// skipped side stored before M10 also reads "not recorded". Null for a
/// set that is not per side, and for one coached on both sides (R6).
String? historyOtherSideText(CompletedSet set) {
  if (set.secondSide != null) return null;
  final coached = set.coachedSide ?? set.selfReported?.side.other;
  if (coached == null) return null;
  final other = switch (set.selfReported) {
    SelfReportedSide(done: true) => 'done, not tracked',
    SelfReportedSide(done: false) => 'skipped',
    null => 'not recorded',
  };
  return '${_cap(coached.other.name)} side $other';
}

String _cap(String s) => s[0].toUpperCase() + s.substring(1);
