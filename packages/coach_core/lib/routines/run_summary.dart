import '../history/history_records.dart';
import 'routine.dart';
import 'routine_run.dart';

/// One step of a routine summary (R3): its exercise and dose, how it
/// turned out, and the counts of the entry it made, if any. Counts only,
/// never a grade (NF-6).
final class StepSummary {
  StepSummary({required this.step, required this.result, this.entry});

  final RoutineStep step;
  final StepResult result;

  /// The stored entry the step made; null for a skipped or not-reached
  /// step, and for one ended before any set was stored (or whose entry
  /// could not be read).
  final ExerciseEntry? entry;

  /// Sets stored.
  int get sets => entry?.sets.length ?? 0;

  /// Reps the camera counted, across the sets and every coached side (R6);
  /// never a self-reported side (D29).
  int get reps => entry?.totalReps ?? 0;

  /// Reps with no form cue, and with one (D44).
  int get withoutCue => entry?.cleanReps ?? 0;
  int get withCue => reps - withoutCue;

  /// Time held across the sets and coached sides, for a hold.
  Duration get held =>
      entry?.sets.fold<Duration>(Duration.zero, (t, s) => t + s.allHeld) ??
      Duration.zero;

  /// Whether the step's exercise is a hold (from its dose).
  bool get isHold => step.dose.isHold;
}

/// The form cue given on the most reps of a run (R3): which rule, of which
/// exercise, and on how many reps. A count only (NF-6).
final class FrequentCue {
  const FrequentCue({
    required this.exerciseId,
    required this.ruleId,
    required this.reps,
  });

  final String exerciseId;
  final String ruleId;

  /// Reps the cue was given on, across every step of [exerciseId].
  final int reps;

  @override
  bool operator ==(Object other) =>
      other is FrequentCue &&
      other.exerciseId == exerciseId &&
      other.ruleId == ruleId &&
      other.reps == reps;
  @override
  int get hashCode => Object.hash(exerciseId, ruleId, reps);
  @override
  String toString() => 'FrequentCue($exerciseId, $ruleId, $reps)';
}

/// What the routine summary shows (R3, RO-4): exercises with stored work
/// out of the total, sets and reps, one line per step, and the most
/// frequent cue. Counts only: no grade, score or praise (NF-6).
final class RoutineRunSummary {
  RoutineRunSummary._(this.steps, this.mostFrequentCue);

  /// The summary of [routine] run with [outcomes] (one per step, as
  /// [RoutineRun.outcomes] once the run is over), reading each step's
  /// entry from [entries] by id. An entry missing from [entries] (its save
  /// failed) counts as none.
  ///
  /// Throws [ArgumentError] if [outcomes] does not have one non-null
  /// outcome per step.
  factory RoutineRunSummary.of(
    Routine routine,
    List<StepOutcome?> outcomes, {
    required Map<int, ExerciseEntry> entries,
  }) {
    if (outcomes.length != routine.steps.length || outcomes.contains(null)) {
      throw ArgumentError.value(outcomes, 'outcomes', 'one per step');
    }
    final steps = [
      for (final (i, step) in routine.steps.indexed)
        StepSummary(
          step: step,
          result: outcomes[i]!.result,
          entry: switch (outcomes[i]!.entryId) {
            final id? => switch (entries[id]) {
              final e? when e.exerciseId == step.exerciseId => e,
              _ => null,
            },
            null => null,
          },
        ),
    ];
    return RoutineRunSummary._(List.unmodifiable(steps), _mostFrequent(steps));
  }

  /// In step order. Unmodifiable.
  final List<StepSummary> steps;

  /// The cue given on the most reps, or null if no rep had one. A tie goes
  /// to the cue given first (step order, then rep order).
  final FrequentCue? mostFrequentCue;

  int get totalExercises => steps.length;

  /// Steps with at least one stored set.
  int get exercisesWithSets => steps.where((s) => s.sets > 0).length;

  int get sets => steps.fold(0, (n, s) => n + s.sets);
  int get reps => steps.fold(0, (n, s) => n + s.reps);

  static FrequentCue? _mostFrequent(List<StepSummary> steps) {
    // Insertion order is first-given order, so a tie keeps the first.
    final counts = <(String, String), int>{};
    for (final s in steps) {
      for (final set in s.entry?.sets ?? const <CompletedSet>[]) {
        for (final rep in set.allReps) {
          for (final rule in rep.flaggedRules.toSet()) {
            final key = (s.step.exerciseId, rule);
            counts[key] = (counts[key] ?? 0) + 1;
          }
        }
      }
    }
    MapEntry<(String, String), int>? best;
    for (final e in counts.entries) {
      if (best == null || e.value > best.value) best = e;
    }
    if (best == null) return null;
    return FrequentCue(
      exerciseId: best.key.$1,
      ruleId: best.key.$2,
      reps: best.value,
    );
  }
}
