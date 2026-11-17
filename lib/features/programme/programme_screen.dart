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
  });

  final Programme programme;

  /// Exercises coached in this run, by exercise id, with their summaries.
  final Map<String, ExerciseSummary> completed;

  /// Opens coaching for one exercise.
  final void Function(BuildContext context, ProgrammeExercise exercise)
  onStartExercise;

  final bool showPlaceholderBanner;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final minutes = (programme.estimatedSeconds / 60).ceil();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Your programme'),
        actions: const [DevToolsButton()],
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
                    Text(
                      'About $minutes '
                      '${minutes == 1 ? 'minute' : 'minutes'}, built from '
                      'your answers.',
                      style: text.bodyLarge,
                    ),
                    for (final exercise in programme.exercises)
                      _ExerciseCard(
                        exercise: exercise,
                        done: completed[exercise.exerciseId],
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
                    'This programme is general exercise guidance based on '
                    'your answers. It is not a diagnosis or treatment.',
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

/// "Done: 8 reps, 2 with a form cue" or "Done: held for 0:20" (FC-7).
String doneText(ExerciseSummary s) {
  if (s.isHold) {
    final t = s.held.inSeconds;
    return 'Done: held for ${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
  }
  final reps = '${s.repCount} ${s.repCount == 1 ? 'rep' : 'reps'}';
  final flagged = s.flaggedRepCount == 0
      ? 'no form cues'
      : '${s.flaggedRepCount} with a form cue';
  return 'Done: $reps, $flagged';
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

  /// The summary if it was coached in this run.
  final ExerciseSummary? done;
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
                if (done case final done?) ...[
                  Icon(Icons.check_circle, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      doneText(done),
                      key: ValueKey('done_${exercise.exerciseId}'),
                      style: text.bodyMedium,
                    ),
                  ),
                ] else
                  const Spacer(),
                const SizedBox(width: 8),
                done == null
                    ? FilledButton(
                        onPressed: onStart,
                        child: const Text('Start'),
                      )
                    : OutlinedButton(
                        onPressed: onStart,
                        child: const Text('Do again'),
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
