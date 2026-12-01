import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../coaching/coaching_providers.dart' show exerciseTableProvider;
import '../posture_check/posture_check_controller.dart'
    show postureChecksProvider;
import '../posture_check/posture_check_screen.dart'
    show headAngleText, shoulderPositionText;
import '../programme/programme_screen.dart' show completedSetText;
import '../programme/set_progression.dart' show feelRatingText;
import 'delete_all_data.dart';
import 'history_providers.dart';

/// Past sessions, newest first, each with its sets, reps or hold time and
/// the reps that got a form cue (HE-1, FC-7). Also where the user deletes
/// all their data (HE-3).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    final checks = ref.watch(postureChecksProvider).value ?? const [];
    final table = ref.watch(exerciseTableProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...switch (history) {
              AsyncData(:final value) when value.isEmpty => [
                const Text(
                  'No sessions yet. Each set you finish is saved here.',
                  key: ValueKey('history_empty'),
                ),
              ],
              AsyncData(:final value) => [
                for (final s in value) _SessionCard(session: s, table: table),
              ],
              AsyncError() => [const Text("Your history couldn't be read.")],
              _ => [const Center(child: CircularProgressIndicator())],
            },
            if (checks.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Posture checks',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              for (final (i, c) in checks.reversed.indexed)
                _PostureCheckTile(check: c, index: i),
            ],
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

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, this.table});

  final SessionRecord session;

  /// The exercise data that gives the rule labels; null while it loads.
  final ExerciseTable? table;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      key: ValueKey('session_${session.id}'),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateText(session.startedAt), style: text.titleMedium),
            Text(
              '${durationText(session.duration)} · '
              '${session.completed ? 'Programme completed' : 'Partly done'}',
              style: text.bodySmall,
            ),
            if (session.feelRating case final rating?)
              Text(
                'How it felt: ${feelRatingText(rating)}',
                key: ValueKey('feel_${session.id}'),
                style: text.bodySmall,
              ),
            const SizedBox(height: 8),
            for (final set in session.sets) ...[
              Text('${set.exerciseName}: ${completedSetText(set)}'),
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

/// One posture check in history (HE-1, HE-5): values only, no label.
class _PostureCheckTile extends StatelessWidget {
  const _PostureCheckTile({required this.check, required this.index});

  final SavedPostureCheck check;
  final int index;

  @override
  Widget build(BuildContext context) {
    final head = check[PostureMeasure.headAngle];
    final shoulder = check[PostureMeasure.shoulderAheadOfHip];
    return Card(
      key: ValueKey('posture_check_$index'),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(dateText(check.checkedAt)),
        subtitle: Text(
          [
            if (head != null) headAngleText(head),
            if (shoulder != null) 'shoulder ${shoulderPositionText(shoulder)}',
            '${check.nearSide.name} side, ${check.captures} captures',
          ].join(' · '),
        ),
      ),
    );
  }
}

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

/// "Under a minute", "1 minute" or "12 minutes".
String durationText(Duration d) {
  final m = d.inMinutes;
  if (m < 1) return 'Under a minute';
  return '$m ${m == 1 ? 'minute' : 'minutes'}';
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
