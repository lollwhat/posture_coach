import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../coaching/coaching_providers.dart' show exerciseTableProvider;
import 'delete_all_data.dart';
import 'history_providers.dart';

/// Past exercise runs, newest first, each with its sets, reps or hold time
/// and the reps that got a form cue (HE-1, FC-7). Also where the user
/// deletes all their data (HE-3).
///
/// A minimal list until M10 rebuilds this screen (developer's decision,
/// M8).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(exerciseEntriesProvider);
    final table = ref.watch(exerciseTableProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...switch (history) {
              AsyncData(:final value) when value.isEmpty => [
                const Text('Nothing here yet.', key: ValueKey('history_empty')),
              ],
              AsyncData(:final value) => [
                for (final e in value) _EntryCard(entry: e, table: table),
              ],
              AsyncError() => [const Text("Your history couldn't be read.")],
              _ => [const Center(child: CircularProgressIndicator())],
            },
            const SizedBox(height: 32),
            OutlinedButton.icon(
              key: const ValueKey('delete_all'),
              icon: const Icon(Icons.delete_forever),
              label: const Text('Delete all my data'),
              onPressed: () => confirmAndDeleteAllData(context, ref),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('about_credits'),
              onPressed: () => context.push<void>(Routes.about),
              child: const Text('About and credits'),
            ),
          ],
        ),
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
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(entry.exerciseName, style: text.titleMedium),
            Text(dateText(entry.startedAt), style: text.bodySmall),
            if (entry.feelRating case final rating?)
              Text(
                'How it felt: ${feelRatingText(rating)}',
                key: ValueKey('feel_${entry.id}'),
                style: text.bodySmall,
              ),
            const SizedBox(height: 8),
            for (final (i, set) in entry.sets.indexed) ...[
              Text(
                numbered
                    ? 'Set ${i + 1}: ${completedSetText(set)}'
                    : completedSetText(set),
              ),
              if (flaggedRepsText(set, table) case final flags?)
                Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 4),
                  child: Text(flags, style: text.bodySmall),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The answers to "How did that feel?" as history shows them (D30).
String feelRatingText(FeelRating rating) => switch (rating) {
  FeelRating.tooEasy => 'Too easy',
  FeelRating.aboutRight => 'About right',
  FeelRating.tooHard => 'Too hard',
};

/// What one coached set did: "8 reps", "8 reps, 2 with a form cue" or
/// "held for 0:20" (FC-7). Says nothing about form when no cue fired: no
/// cue does not mean good form.
String setText(ExerciseSummary s) {
  if (s.isHold) {
    final t = s.held.inSeconds;
    return 'held for ${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
  }
  final reps = '${s.repCount} ${s.repCount == 1 ? 'rep' : 'reps'}';
  return s.flaggedRepCount == 0
      ? reps
      : '$reps, ${s.flaggedRepCount} with a form cue';
}

/// [set] as history shows it. For a per-side exercise the tracked side and
/// the self-reported side are kept apart (D29): "Left side 8 reps
/// (tracked); right side done, not tracked". A Skip is not stored, so a
/// skipped side reads "not recorded", like one never answered.
String completedSetText(CompletedSet set) {
  final coached = set.coachedSide ?? set.selfReported?.side.other;
  if (coached == null) return setText(set.summary);
  final other = switch (set.selfReported) {
    SelfReportedSide(done: true) => 'done, not tracked',
    SelfReportedSide(done: false) => 'skipped',
    null => 'not recorded',
  };
  return '${_cap(coached.name)} side ${setText(set.summary)} (tracked); '
      '${coached.other.name} side $other';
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

/// "Form cues: rep 2 (Trunk leaning), rep 4 (Elbows uneven, Shallow rep)",
/// or null when no rep was flagged (FC-7). Rules show their history label
/// from the exercise data (HE-1); a rule without one shows "Form cue", and
/// so does every rule while [table] is still loading. For a per-side
/// exercise the cues are the tracked side's, and say so: "Form cues, left
/// side: …" (D29).
String? flaggedRepsText(CompletedSet set, ExerciseTable? table) {
  String label(String ruleId) =>
      table?.historyLabelFor(set.exerciseId, ruleId) ?? fallbackHistoryLabel;
  final flagged = [
    for (final r in set.reps)
      if (r.flagged)
        'rep ${r.number} (${r.flaggedRules.map(label).join(', ')})',
  ];
  if (flagged.isEmpty) return null;
  final side = (set.coachedSide ?? set.selfReported?.side.other)?.name;
  return 'Form cues${side == null ? '' : ', $side side'}: '
      '${flagged.join(', ')}';
}
