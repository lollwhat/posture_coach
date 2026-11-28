import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../intake/intake_controller.dart';
import '../onboarding/onboarding_controller.dart';
import '../posture_check/posture_check_controller.dart'
    show postureChecksProvider;
import '../posture_check/posture_check_screen.dart'
    show headAngleText, shoulderPositionText;
import '../programme/programme_screen.dart' show completedSetText;
import '../programme/set_progression.dart' show feelRatingText;
import 'history_providers.dart';
import 'user_data_store.dart';

/// Deletes everything stored about the user and returns the app to the
/// start of onboarding (HE-3, NF-5). Throws if the store fails; nothing in
/// memory is reset then.
final deleteAllDataProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    await deleteAllUserData(
      ref.read(userDataStoreProvider),
      ref.read(settingsRepositoryProvider),
    );
    ref.read(storedAtStartProvider.notifier).clear();
    ref.invalidate(intakeControllerProvider);
    ref.invalidate(historyProvider);
    ref.invalidate(postureChecksProvider);
    // Last: the router then leaves this screen for the disclaimer.
    ref.read(onboardingControllerProvider.notifier).reset();
  },
);

/// Past sessions, newest first, each with its sets, reps or hold time and
/// the reps that got a form cue (HE-1, FC-7). Also where the user deletes
/// all their data (HE-3).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    final checks = ref.watch(postureChecksProvider).value ?? const [];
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
                for (final s in value) _SessionCard(session: s),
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
              onPressed: () => _confirmDelete(context, ref),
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

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete all your data?'),
        content: const Text(
          'This removes your answers, your programme, your session history, '
          'your posture checks and your onboarding choices from this phone. '
          'It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm_delete_all'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(deleteAllDataProvider)();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Your data couldn't be deleted. Please try again."),
          ),
        );
      }
    }
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final SessionRecord session;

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
              if (flaggedRepsText(set) case final flags?)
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

/// "Form cues: rep 2 (trunk_lean), rep 4 (elbow_drop, trunk_lean)", or
/// null when no rep was flagged (FC-7). For a per-side exercise the cues
/// are the tracked side's, and say so: "Form cues, left side: …" (D29).
String? flaggedRepsText(CompletedSet set) {
  final flagged = [
    for (final r in set.reps)
      if (r.flagged) 'rep ${r.number} (${r.flaggedRules.join(', ')})',
  ];
  if (flagged.isEmpty) return null;
  final side = (set.coachedSide ?? set.selfReported?.side.other)?.name;
  return 'Form cues${side == null ? '' : ', $side side'}: '
      '${flagged.join(', ')}';
}
