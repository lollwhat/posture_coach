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
    this.next,
    this.onFinishSession,
    this.saveFailed = false,
    this.sessionFinished = false,
    this.onOpenHistory,
    this.onOpenPostureCheck,
    this.offeredSets,
    this.onAnswerOffer,
  });

  final Programme programme;

  /// Sets of today's open session, by exercise id, in order.
  final Map<String, List<CompletedSet>> completed;

  /// The one main action (D28): the next set, the next exercise or Finish
  /// session. No main action when null.
  final NextStep? next;

  /// Ends today's session. Offered as the main action once every exercise
  /// has its sets, and as a smaller button before that once a set is done.
  final VoidCallback? onFinishSession;

  /// Opens coaching for one exercise.
  final void Function(BuildContext context, ProgrammeExercise exercise)
  onStartExercise;

  final bool showPlaceholderBanner;

  /// A set could not be saved to history.
  final bool saveFailed;

  /// Today's session was finished and no set has been done since (D28).
  final bool sessionFinished;

  /// Opens session history; no button when null.
  final VoidCallback? onOpenHistory;

  /// Opens the posture check (HE-5); no button when null. Offered before
  /// the first session too.
  final VoidCallback? onOpenPostureCheck;

  /// Sets of each exercise offered for this session after a rating of Too
  /// easy or About right (D30); no offer when null. Shown only before the
  /// first set.
  final int? offeredSets;

  /// The user accepted (true) or declined the offer.
  final void Function(bool accepted)? onAnswerOffer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final minutes = (programme.estimatedSeconds / 60).ceil();
    final next = this.next;
    final started = completed.isNotEmpty;
    return Scaffold(
      bottomNavigationBar: next == null
          ? null
          : _MainAction(
              label: mainActionText(next, started: started),
              onPressed: switch (next) {
                DoSet(:final exercise) => () => onStartExercise(
                  context,
                  exercise,
                ),
                FinishSession() => onFinishSession,
              },
              onFinishEarly: next is DoSet && started && onFinishSession != null
                  ? () => _confirmFinishEarly(context, onFinishSession!)
                  : null,
            ),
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
                    if (sessionFinished) const _FinishedNote(),
                    if (offeredSets case final sets?
                        when !started && onAnswerOffer != null)
                      _SetOfferCard(sets: sets, onAnswer: onAnswerOffer!),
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
                  if (onOpenPostureCheck != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: OutlinedButton.icon(
                        key: const ValueKey('open_posture_check'),
                        icon: const Icon(Icons.accessibility_new),
                        label: const Text('Posture check'),
                        onPressed: onOpenPostureCheck,
                      ),
                    ),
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

/// The main action's label (D28): "Start Wall slide", "Start set 2 of 2:
/// Wall slide", "Next exercise: Split squat" or "Finish session".
/// [started]: a set has been done in this session.
String mainActionText(NextStep next, {required bool started}) => switch (next) {
  DoSet(:final exercise, setNumber: 1) when started =>
    'Next exercise: ${exercise.name}',
  DoSet(:final exercise, setNumber: 1) => 'Start ${exercise.name}',
  DoSet(:final exercise, :final setNumber) =>
    'Start set $setNumber of ${exercise.sets}: ${exercise.name}',
  FinishSession() => 'Finish session',
};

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

/// [set] as the programme and history show it. For a per-side exercise the
/// tracked side and the self-reported side are kept apart (D29): "Left side
/// 8 reps (tracked); right side done, not tracked". A Skip is not stored, so
/// in history a skipped side reads "not recorded", like one never answered.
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

/// Progress on [e] today: "Set 1 of 2 done: 8 reps" or "All 2 sets
/// done. Last set: 8 reps". Each Start coaches one set.
String progressText(ProgrammeExercise e, List<CompletedSet> done) {
  final last = completedSetText(done.last);
  final full = fullSetCount(done);
  if (full >= e.sets) {
    return 'All ${e.sets} ${e.sets == 1 ? 'set' : 'sets'} done. '
        'Last set: $last';
  }
  return full == done.length
      ? 'Set $full of ${e.sets} done: $last'
      : '$full of ${e.sets} sets done. Last set: $last';
}

/// How many of [sets] count towards the prescribed sets.
int fullSetCount(Iterable<CompletedSet> sets) =>
    sets.where((s) => s.countsAsFullSet).length;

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

  /// The sets of the open session, in order.
  final List<CompletedSet> done;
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
                // Secondary: the main action at the bottom leads the way
                // (D28); these let the user pick an exercise or add a set.
                if (done.isEmpty)
                  OutlinedButton(onPressed: onStart, child: const Text('Start'))
                // Counts every set done, as the main action does (D29).
                else if (done.length < exercise.sets)
                  OutlinedButton(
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

/// Finishing before every exercise has its sets is easy to tap by mistake,
/// right under the main action, so it asks first (D28).
Future<void> _confirmFinishEarly(
  BuildContext context,
  VoidCallback onFinish,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Finish the session now?'),
      content: const Text(
        "Some exercises still have sets left. What you've done is saved "
        'either way.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep going'),
        ),
        FilledButton(
          key: const ValueKey('confirm_finish_early'),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Finish session'),
        ),
      ],
    ),
  );
  if (confirmed == true) onFinish();
}

/// Shown after Finish session until the next set (D28), so a fresh Start
/// does not read as unfinished work.
class _FinishedNote extends StatelessWidget {
  const _FinishedNote();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: const ValueKey('session_finished_note'),
      color: colors.primaryContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.check_circle),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                "Today's session is finished and saved in your history. "
                'You can start another one whenever you like.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The D30 offer: after a session rated Too easy or About right, more
/// sets of each exercise, which the user accepts or declines.
class _SetOfferCard extends StatelessWidget {
  const _SetOfferCard({required this.sets, required this.onAnswer});

  final int sets;
  final void Function(bool accepted) onAnswer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      key: const ValueKey('set_offer'),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ready for $sets sets?', style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Your last session was not too hard. Would you like to do '
              '$sets sets of each exercise from now on?',
              style: text.bodyMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  key: const ValueKey('accept_offer'),
                  onPressed: () => onAnswer(true),
                  child: Text('Yes, $sets sets'),
                ),
                TextButton(
                  key: const ValueKey('decline_offer'),
                  onPressed: () => onAnswer(false),
                  child: Text(
                    'Stay at ${sets - 1} set${sets - 1 == 1 ? '' : 's'}',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The one main action, always in view at the bottom (D28), with "Finish
/// session" under it while the session is not done yet.
class _MainAction extends StatelessWidget {
  const _MainAction({
    required this.label,
    required this.onPressed,
    required this.onFinishEarly,
  });

  final String label;
  final VoidCallback? onPressed;
  final VoidCallback? onFinishEarly;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            key: const ValueKey('main_action'),
            onPressed: onPressed,
            child: Text(label, textAlign: TextAlign.center),
          ),
          if (onFinishEarly != null)
            TextButton(
              key: const ValueKey('finish_early'),
              onPressed: onFinishEarly,
              child: const Text('Finish session'),
            ),
        ],
      ),
    ),
  );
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
