import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/dev_tools.dart';
import '../intake/content_screens.dart';

/// The generated programme: each exercise with its sets, reps or holds, and
/// the reasons it is there (RE-2).
class ProgrammeScreen extends StatelessWidget {
  const ProgrammeScreen({
    super.key,
    required this.programme,
    required this.onStartExercise,
    this.showPlaceholderBanner = false,
    this.completed = const {},
    this.saveFailed = false,
    this.onOpenHistory,
  });

  final Programme programme;

  /// Sets coached today, by exercise id, with their summaries.
  final Map<String, List<ExerciseSummary>> completed;

  /// Opens coaching for one exercise.
  final void Function(BuildContext context, ProgrammeExercise exercise)
  onStartExercise;

  final bool showPlaceholderBanner;

  /// A set could not be saved to history.
  final bool saveFailed;

  /// Opens session history; no button when null.
  final VoidCallback? onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final minutes = (programme.estimatedSeconds / 60).ceil();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Your programme'),
        actions: [
          if (onOpenHistory != null)
            IconButton(
              key: const ValueKey('open_history'),
              tooltip: 'History',
              icon: const Icon(Icons.history),
              onPressed: onOpenHistory,
            ),
          const DevToolsButton(),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showPlaceholderBanner) const PlaceholderContentBanner(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (programme.exercises.isEmpty)
                    Text(
                      "This version of the app can't coach any of the "
                      'exercises that match your answers yet, so there is '
                      'nothing to show.',
                      style: text.bodyLarge,
                    )
                  else ...[
                    if (saveFailed)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          "Your sets can't be saved to your history right "
                          'now. They are shown here until you close the app.',
                          key: ValueKey('save_failed'),
                        ),
                      ),
                    Text(
                      'About $minutes '
                      '${minutes == 1 ? 'minute' : 'minutes'}, built from '
                      'your answers.',
                      style: text.bodyLarge,
                    ),
                    for (final exercise in programme.exercises)
                      _ExerciseCard(
                        exercise: exercise,
                        done: completed[exercise.exerciseId] ?? const [],
                        onStart: () => onStartExercise(context, exercise),
                      ),
                    if (programme.omittedForTime.isNotEmpty)
                      const _Note(
                        'Some exercises were left out to fit the time you '
                        'have.',
                      ),
                    if (programme.omittedWithoutCoaching.isNotEmpty)
                      const _Note(
                        "Some exercises were left out because this version "
                        "of the app can't coach them yet.",
                      ),
                  ],
                  const _Note(
                    'This is general exercise guidance based on your '
                    'answers, not medical advice. It is not a diagnosis or '
                    'treatment.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What one coached set did: "8 reps", "8 reps, 2 with a form cue" or
/// "held for 0:20" (FC-7). Says nothing about form when no cue fired: with
/// rule thresholds still unset, no cue does not mean good form.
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

/// Progress on [e] today: "Set 1 of 2 done: 8 reps" or "All 2 sets
/// done. Last set: 8 reps". Each Start coaches one set; a per-side
/// exercise is coached on one side only (D15).
String progressText(ProgrammeExercise e, List<ExerciseSummary> done) {
  final last = setText(done.last);
  return done.length >= e.sets
      ? 'All ${e.sets} ${e.sets == 1 ? 'set' : 'sets'} done. Last set: $last'
      : 'Set ${done.length} of ${e.sets} done: $last';
}

/// "2 × 8 reps each side" or "2 × 20 second hold".
String dosageText(ProgrammeExercise e) {
  final amount = switch (e) {
    ProgrammeExercise(:final reps?) => '$reps ${reps == 1 ? 'rep' : 'reps'}',
    _ => '${e.holdSeconds} second hold',
  };
  return '${e.sets} × $amount${e.perSide ? ' each side' : ''}';
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.done,
    required this.onStart,
  });

  final ProgrammeExercise exercise;

  /// The sets coached in this run, in order.
  final List<ExerciseSummary> done;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: ValueKey('exercise_${exercise.exerciseId}'),
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(exercise.name, style: text.titleLarge),
            const SizedBox(height: 4),
            Text(dosageText(exercise), style: text.titleMedium),
            const SizedBox(height: 8),
            for (final reason in exercise.reasons)
              Text(reason, style: text.bodyMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                if (done.isNotEmpty) ...[
                  Icon(Icons.check_circle, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      progressText(exercise, done),
                      key: ValueKey('done_${exercise.exerciseId}'),
                      style: text.bodyMedium,
                    ),
                  ),
                ] else
                  const Spacer(),
                const SizedBox(width: 8),
                if (done.isEmpty)
                  FilledButton(onPressed: onStart, child: const Text('Start'))
                else if (done.length < exercise.sets)
                  FilledButton(
                    onPressed: onStart,
                    child: Text('Start set ${done.length + 1}'),
                  )
                else
                  OutlinedButton(
                    onPressed: onStart,
                    child: const Text('Do another set'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}
