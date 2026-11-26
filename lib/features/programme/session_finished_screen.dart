import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../history/history_providers.dart';
import '../history/history_screen.dart' show durationText;
import 'programme_run.dart';
import 'programme_screen.dart';

/// The short summary after Finish session (D28): whether the programme was
/// completed, how long it took and the sets of each exercise. Done goes back
/// to the programme, which then starts a new session.
class SessionFinishedScreen extends ConsumerWidget {
  const SessionFinishedScreen({
    super.key,
    required this.session,
    required this.programme,
  });

  final SessionRecord session;

  /// The programme the session followed, for exercise order and set counts;
  /// null shows the sets in the order they were done.
  final Programme? programme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final notSaved =
        ref.watch(currentSessionProvider.select((s) => s.saveFailed)) ||
        ref.watch(storedAtStartProvider.select((s) => s.notSaved));
    final byExercise = <String, List<CompletedSet>>{};
    for (final s in session.sets) {
      (byExercise[s.exerciseId] ??= []).add(s);
    }
    final exercises = programme?.exercises ?? const <ProgrammeExercise>[];
    final listed = {for (final e in exercises) e.exerciseId};
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Session finished'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              session.completed
                  ? 'Well done, you did every exercise in your programme.'
                  : 'You finished part of your programme.',
              key: const ValueKey('session_result'),
              style: text.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(durationText(session.duration), style: text.bodyMedium),
            const SizedBox(height: 16),
            for (final e in exercises)
              _ExerciseResult(
                name: e.name,
                sets: byExercise[e.exerciseId] ?? const [],
                prescribed: e.sets,
              ),
            // Sets of an exercise the programme no longer has.
            for (final MapEntry(key: id, value: sets) in byExercise.entries)
              if (!listed.contains(id))
                _ExerciseResult(name: sets.first.exerciseName, sets: sets),
            const SizedBox(height: 8),
            Text(
              notSaved
                  ? "Some sets couldn't be saved to your history."
                  : 'Saved to your history.',
              style: text.bodyMedium,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const ValueKey('session_done'),
            onPressed: () => context.go(Routes.programme),
            child: const Text('Done'),
          ),
        ),
      ),
    );
  }
}

class _ExerciseResult extends StatelessWidget {
  const _ExerciseResult({
    required this.name,
    required this.sets,
    this.prescribed,
  });

  final String name;
  final List<CompletedSet> sets;
  final int? prescribed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final full = fullSetCount(sets);
    final count = switch (prescribed) {
      final n? => '$full of $n ${n == 1 ? 'set' : 'sets'}',
      null => '$full ${full == 1 ? 'set' : 'sets'}',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$name: ${sets.isEmpty ? 'not done' : count}',
            style: text.titleMedium,
          ),
          for (final (i, s) in sets.indexed)
            Text(
              'Set ${i + 1}: ${completedSetText(s)}',
              style: text.bodyMedium,
            ),
        ],
      ),
    );
  }
}
