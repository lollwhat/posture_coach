import 'routine.dart';

/// Where a routine run is (D51, RO-4).
sealed class RunState {
  const RunState();

  /// Whether the run is over: [RunFinished] or [RunEndedEarly].
  bool get isOver => false;
}

/// The screen before step [step]: what is next, the rest countdown and,
/// when the camera view changes, how to turn. The first step opens with one
/// too, so its setup shows.
final class ChangeOver extends RunState {
  const ChangeOver(this.step);
  final int step;

  @override
  bool operator ==(Object other) => other is ChangeOver && other.step == step;
  @override
  int get hashCode => Object.hash(ChangeOver, step);
  @override
  String toString() => 'ChangeOver($step)';
}

/// Step [step] is being coached.
final class Exercising extends RunState {
  const Exercising(this.step);
  final int step;

  @override
  bool operator ==(Object other) => other is Exercising && other.step == step;
  @override
  int get hashCode => Object.hash(Exercising, step);
  @override
  String toString() => 'Exercising($step)';
}

/// Paused (a pause button, or leaving the app) from [previous].
final class Paused extends RunState {
  const Paused(this.previous);

  /// A [ChangeOver] or [Exercising] state; resuming returns to it.
  final RunState previous;

  @override
  bool operator ==(Object other) =>
      other is Paused && other.previous == previous;
  @override
  int get hashCode => Object.hash(Paused, previous);
  @override
  String toString() => 'Paused($previous)';
}

/// Every step was done, partly done or skipped.
final class RunFinished extends RunState {
  const RunFinished();
  @override
  bool get isOver => true;
  @override
  bool operator ==(Object other) => other is RunFinished;
  @override
  int get hashCode => (RunFinished).hashCode;
  @override
  String toString() => 'RunFinished()';
}

/// The user ended the run before its last step was over.
final class RunEndedEarly extends RunState {
  const RunEndedEarly();
  @override
  bool get isOver => true;
  @override
  bool operator ==(Object other) => other is RunEndedEarly;
  @override
  int get hashCode => (RunEndedEarly).hashCode;
  @override
  String toString() => 'RunEndedEarly()';
}

/// Something the user or the app did during a run.
sealed class RunEvent {
  const RunEvent();
}

/// Leave the change-over and start coaching its step.
final class StartStep extends RunEvent {
  const StartStep();
  @override
  String toString() => 'StartStep()';
}

/// The step's coaching ended, and its [ExerciseEntry] was stored as
/// [entryId]. [complete] is true if every set reached its target (done),
/// false if the user stopped during it (partly done).
final class StepDone extends RunEvent {
  /// Throws [ArgumentError] unless [entryId] is a stored entry's id (above
  /// 0).
  StepDone({required this.entryId, required this.complete}) {
    if (entryId <= 0) {
      throw ArgumentError.value(entryId, 'entryId', 'entry not stored');
    }
  }
  final int entryId;
  final bool complete;
  @override
  String toString() => 'StepDone($entryId, complete: $complete)';
}

/// Skip the step: from its change-over, or while coaching it before any set
/// was stored. It gets no entry.
final class SkipStep extends RunEvent {
  const SkipStep();
  @override
  String toString() => 'SkipStep()';
}

final class PauseRun extends RunEvent {
  const PauseRun();
  @override
  String toString() => 'PauseRun()';
}

final class ResumeRun extends RunEvent {
  const ResumeRun();
  @override
  String toString() => 'ResumeRun()';
}

/// End the run now. While coaching, [entryId] is the step's stored entry,
/// or null if no set was stored yet; the step is partly done. From a
/// change-over (paused or not) the step is not reached, and [entryId] must
/// be null: [RoutineRun.on] throws a [StateError] otherwise, since only a
/// runner bug can send one (developer's decision, 8 Dec).
final class EndEarly extends RunEvent {
  /// Throws [ArgumentError] if [entryId] is given and not above 0.
  EndEarly({this.entryId}) {
    if (entryId case final id? when id <= 0) {
      throw ArgumentError.value(id, 'entryId', 'entry not stored');
    }
  }
  final int? entryId;
  @override
  String toString() => 'EndEarly($entryId)';
}

/// How one step of a run turned out (RO-4).
enum StepResult {
  /// Every set reached its target.
  done,

  /// Stopped or ended during the step.
  partlyDone,

  /// Skipped; has no entry.
  skipped,

  /// The run ended before the step started.
  notReached,
}

/// One step's outcome, with the stored [ExerciseEntry] it made, if any.
final class StepOutcome {
  /// Throws [ArgumentError] if a done step has no entry, or a skipped or
  /// not-reached step has one.
  StepOutcome(this.result, {this.entryId}) {
    final needsEntry = result == StepResult.done;
    final mayHaveEntry = needsEntry || result == StepResult.partlyDone;
    if ((needsEntry && entryId == null) || (!mayHaveEntry && entryId != null)) {
      throw ArgumentError.value(entryId, 'entryId', 'not allowed for $result');
    }
  }

  final StepResult result;

  /// The step's stored entry; null for skipped and not-reached steps, and
  /// for a partly done step that ended before any set was stored.
  final int? entryId;

  @override
  bool operator ==(Object other) =>
      other is StepOutcome &&
      other.result == result &&
      other.entryId == entryId;
  @override
  int get hashCode => Object.hash(result, entryId);
  @override
  String toString() => 'StepOutcome(${result.name}, $entryId)';
}

/// One run of a routine (D51, RO-4): a pure state machine. It has no timers;
/// the app drives time (rest countdowns) and sends [RunEvent]s.
///
/// Immutable: [on] returns the next run. Uses no form cues or reps.
final class RoutineRun {
  /// A new run of [routine], at the first step's change-over.
  RoutineRun(this.routine)
    : state = const ChangeOver(0),
      outcomes = List.unmodifiable(
        List<StepOutcome?>.filled(routine.steps.length, null),
      );

  RoutineRun._(this.routine, this.state, List<StepOutcome?> outcomes)
    : outcomes = List.unmodifiable(outcomes);

  final Routine routine;
  final RunState state;

  /// One per step, in step order: null until the step is over. Once the
  /// run is over, none is null. Unmodifiable.
  final List<StepOutcome?> outcomes;

  bool get isOver => state.isOver;

  /// The run after [event], or this run unchanged if [event] does not apply
  /// in [state] (for example [StepDone] at a change-over, or anything once
  /// the run is over).
  ///
  /// Throws [StateError] for [EndEarly] with an entry at a change-over,
  /// paused or not: a change-over has no entry, so that is a runner bug.
  RoutineRun on(RunEvent event) => switch (state) {
    ChangeOver(:final step) => _atChangeOver(step, event),
    Exercising(:final step) => _whileExercising(step, event),
    Paused(:final previous) => switch ((event, previous)) {
      (ResumeRun(), _) => _withState(previous),
      // Ending early while paused ends as it would from [previous].
      (EndEarly(entryId: null), ChangeOver(:final step)) => _end(step, null),
      (EndEarly(), ChangeOver(:final step)) => _entryAtChangeOver(step),
      (EndEarly(:final entryId), Exercising(:final step)) => _end(
        step,
        StepOutcome(StepResult.partlyDone, entryId: entryId),
      ),
      _ => this,
    },
    RunFinished() || RunEndedEarly() => this,
  };

  RoutineRun _atChangeOver(int step, RunEvent event) => switch (event) {
    StartStep() => _withState(Exercising(step)),
    SkipStep() => _close(step, StepOutcome(StepResult.skipped)),
    PauseRun() => _withState(Paused(ChangeOver(step))),
    EndEarly(entryId: null) => _end(step, null),
    EndEarly() => _entryAtChangeOver(step),
    _ => this,
  };

  Never _entryAtChangeOver(int step) => throw StateError(
    'EndEarly with an entry at the change-over of step $step: a '
    'change-over has no entry',
  );

  RoutineRun _whileExercising(int step, RunEvent event) => switch (event) {
    StepDone(:final entryId, :final complete) => _close(
      step,
      StepOutcome(
        complete ? StepResult.done : StepResult.partlyDone,
        entryId: entryId,
      ),
    ),
    SkipStep() => _close(step, StepOutcome(StepResult.skipped)),
    PauseRun() => _withState(Paused(Exercising(step))),
    EndEarly(:final entryId) => _end(
      step,
      StepOutcome(StepResult.partlyDone, entryId: entryId),
    ),
    _ => this,
  };

  RoutineRun _withState(RunState next) => RoutineRun._(routine, next, outcomes);

  /// [step] is over with [outcome]; on to the next step's change-over, or
  /// finished after the last.
  RoutineRun _close(int step, StepOutcome outcome) {
    final next = [...outcomes]..[step] = outcome;
    final last = step == routine.steps.length - 1;
    return RoutineRun._(
      routine,
      last ? const RunFinished() : ChangeOver(step + 1),
      next,
    );
  }

  /// Ended early at [step], which gets [outcome] (null: not reached); every
  /// later step is not reached.
  RoutineRun _end(int step, StepOutcome? outcome) {
    final next = [...outcomes];
    for (var i = step; i < next.length; i++) {
      next[i] = StepOutcome(StepResult.notReached);
    }
    if (outcome != null) next[step] = outcome;
    return RoutineRun._(routine, const RunEndedEarly(), next);
  }

  @override
  String toString() => 'RoutineRun($state, $outcomes)';
}
