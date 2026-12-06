import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/history_chart.dart';
import '../../app/widgets/rep_row.dart';
import '../../app/widgets/states.dart';
import '../coaching/coaching_providers.dart' show exerciseTableProvider;
import '../home/home_content.dart';
import 'delete_all_data.dart';
import 'history_providers.dart';

/// Past exercise runs (M10, HE-1): one section per exercise that has
/// entries, in home-catalogue order, each with a small chart of reps without
/// a form cue out of all reps over its last [historyChartEntries] entries,
/// then its entries newest first. Also where the user deletes all their
/// data (HE-3). About is reached from the home app bar only (developer's
/// decision, M10).
///
/// Unfinished entries (a run left during the rest or set 2, or the app
/// closed before the final summary was left) are listed with a note and
/// counted in the chart: their reps were done (developer's decision, M10).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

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
    final deleteAll = SecondaryButton(
      key: const ValueKey('delete_all'),
      label: 'Delete all my data',
      outlined: true,
      onPressed: () => confirmAndDeleteAllData(context, ref),
    );
    // One scrolling page, so the delete button stays reachable at large
    // text sizes.
    Widget withDelete(Widget state) => CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            children: [
              Expanded(child: state),
              Padding(
                padding: const EdgeInsets.all(Spacing.screen),
                child: deleteAll,
              ),
            ],
          ),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: const AppBarTitle('History')),
      body: SafeArea(
        child: switch (history) {
          AsyncData(:final value) when value.isEmpty => withDelete(
            const EmptyState(
              key: ValueKey('history_empty'),
              message: 'Nothing here yet.',
            ),
          ),
          AsyncData(:final value) => ListView(
            padding: const EdgeInsets.all(Spacing.screen),
            children: [
              for (final section in historySections(value, order))
                _SectionView(section: section, table: table),
              const SizedBox(height: Spacing.l),
              deleteAll,
            ],
          ),
          AsyncError() => withDelete(
            ErrorState(
              message: "Your history couldn't be read.",
              onRetry: () => ref.invalidate(exerciseEntriesProvider),
            ),
          ),
          _ => withDelete(const LoadingState(label: 'Loading your history')),
        },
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
    final text = Theme.of(context).textTheme;
    return Padding(
      key: ValueKey('history_section_${section.exerciseId}'),
      padding: const EdgeInsets.only(bottom: Spacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(section.exerciseName, style: text.titleLarge),
          ),
          const SizedBox(height: Spacing.m),
          Card(
            margin: const EdgeInsets.only(bottom: Spacing.l),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.l),
              child: HistoryChart(
                key: ValueKey('history_chart_${section.exerciseId}'),
                points: section.chart,
                semanticsLabel: chartSemantics(section.chart),
              ),
            ),
          ),
          for (final e in section.entries) _EntryCard(entry: e, table: table),
        ],
      ),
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
    final numbered = entry.sets.length > 1;
    return Card(
      key: ValueKey('entry_${entry.id}'),
      margin: const EdgeInsets.only(bottom: Spacing.m),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateText(entry.startedAt), style: text.titleSmall),
            Text(
              setsDoneText(entry.sets.length),
              key: ValueKey('sets_done_${entry.id}'),
              style: text.bodySmall,
            ),
            if (!entry.isFinished)
              Text(
                unfinishedText,
                key: ValueKey('unfinished_${entry.id}'),
                style: text.bodySmall,
              ),
            if (entry.feelRating case final rating?)
              Text(
                'How it felt: ${feelRatingText(rating)}',
                key: ValueKey('feel_${entry.id}'),
                style: text.bodySmall,
              ),
            for (final (i, set) in entry.sets.indexed)
              _SetView(
                set: set,
                title: numbered ? 'Set ${i + 1}' : null,
                table: table,
              ),
          ],
        ),
      ),
    );
  }
}

/// One set: reps or hold time, the rep row with its total line and cued
/// reps (D44), and for a per-side set the self-reported side (D29).
class _SetView extends StatelessWidget {
  const _SetView({required this.set, this.title, this.table});

  final CompletedSet set;
  final String? title;
  final ExerciseTable? table;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final row = RepRow.of(
      set.reps,
      (ruleId) =>
          table?.historyLabelFor(set.exerciseId, ruleId) ??
          fallbackHistoryLabel,
    );
    final other = historyOtherSideText(set);
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title == null
                ? completedSetText(set)
                : '$title: ${completedSetText(set)}',
          ),
          if (!set.isHold && row.total > 0) ...[
            const SizedBox(height: Spacing.xs),
            RepRowView(row: row),
            const SizedBox(height: Spacing.xs),
            Text(repRowTotalText(row), style: text.bodySmall),
            for (final cued in row.cued)
              Text(cuedRepsText(cued), style: text.bodySmall),
          ],
          if (other != null) Text(other),
        ],
      ),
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
          '${p.total == 0 ? 'no reps counted' : '${p.withoutCue} of ${p.total} ${p.total == 1 ? 'rep' : 'reps'} without a form cue'}'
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
/// tracked side, "Left side 8 reps (tracked)" (D29). The self-reported side
/// is [historyOtherSideText].
String completedSetText(CompletedSet set) {
  final coached = set.coachedSide ?? set.selfReported?.side.other;
  if (coached == null) return setText(set.summary);
  return '${_cap(coached.name)} side ${setText(set.summary)} (tracked)';
}

/// The self-reported side of a per-side set (D29): "Right side done, not
/// tracked", "Right side skipped", or "Right side not recorded" when it was
/// never answered (the app closed first). Skip is stored since M10, so a
/// skipped side stored before M10 also reads "not recorded". Null for a
/// set that is not per side.
String? historyOtherSideText(CompletedSet set) {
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

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Fri 20 Nov 2026, 09:05", in local time.
String dateText(DateTime t) {
  final l = t.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${_weekdays[l.weekday - 1]} ${l.day} ${_months[l.month - 1]} '
      '${l.year}, ${two(l.hour)}:${two(l.minute)}';
}
