import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coaching/coaching_run.dart';
import '../coaching/coaching_run_screen.dart';
import '../history/exercise_history_repository.dart';
import '../history/history_providers.dart';
import '../history/routine_run_repository.dart';

/// One step's exercise, as the runner needs it: the catalogue entry (name,
/// per side) and the coaching data (camera view, setup, figure).
typedef RunExercise = ({
  CatalogueExercise catalogue,
  ExerciseDefinition exercise,
});

/// What to run (D51): a routine, or a single exercise as a one-step
/// routine ([single], RO-1), with each step's exercise. [presetId] names
/// the preset run, exactly when [routine] is a preset.
///
/// Compared by identity: each start of a run is a new request, so it gets
/// its own controller.
final class RoutineRunRequest {
  RoutineRunRequest({
    required this.routine,
    required List<RunExercise> exercises,
    this.presetId,
    this.single = false,
  }) : exercises = List.unmodifiable(exercises) {
    if (exercises.length != routine.steps.length) {
      throw ArgumentError.value(exercises, 'exercises', 'one per step');
    }
    for (final (i, e) in exercises.indexed) {
      if (e.catalogue.id != routine.steps[i].exerciseId ||
          e.exercise.id != routine.steps[i].exerciseId) {
        throw ArgumentError.value(e, 'exercises', 'not step $i\'s exercise');
      }
    }
    if (single && routine.steps.length != 1) {
      throw ArgumentError.value(routine, 'routine', 'single needs one step');
    }
  }

  /// A single exercise at [dose] (RO-1): a one-step routine named after it.
  factory RoutineRunRequest.single(RunExercise exercise, Dose dose) =>
      RoutineRunRequest(
        routine: Routine.single(exercise.catalogue, dose),
        exercises: [exercise],
        single: true,
      );

  final Routine routine;

  /// One per step, in step order. Unmodifiable.
  final List<RunExercise> exercises;
  final String? presetId;

  /// A single exercise: no change-over, and its last set summary ends the
  /// run (no routine summary, RO-1).
  final bool single;
}

/// Where the runner is (R3): the run itself ([RoutineRun]) and what the
/// screens need besides it.
@immutable
final class RoutineRunView {
  const RoutineRunView({
    required this.run,
    this.stepHasSets = false,
    this.saveFailed = false,
    this.summary,
    this.finishedAt,
  });

  final RoutineRun run;

  /// A set of the current step has ended, so the step can no longer be
  /// skipped (R1): the pause sheet offers to end the exercise instead.
  final bool stepHasSets;

  /// Saving part of the run failed. What is on screen stays.
  final bool saveFailed;

  /// Once the run is over and its entries are read: the routine summary.
  final RoutineRunSummary? summary;

  /// When the run finished or was ended.
  final DateTime? finishedAt;

  RoutineRunView copyWith({
    RoutineRun? run,
    bool? stepHasSets,
    bool? saveFailed,
    RoutineRunSummary? summary,
    DateTime? finishedAt,
  }) => RoutineRunView(
    run: run ?? this.run,
    stepHasSets: stepHasSets ?? this.stepHasSets,
    saveFailed: saveFailed ?? this.saveFailed,
    summary: summary ?? this.summary,
    finishedAt: finishedAt ?? this.finishedAt,
  );
}

final routineRunProvider = NotifierProvider.autoDispose
    .family<RoutineRunController, RoutineRunView, RoutineRunRequest>(
      RoutineRunController.new,
    );

/// Runs a routine (R3, D51, RO-4): drives R1's [RoutineRun] and chains one
/// [CoachingRunController] per step at that step's dose. A single exercise
/// is a one-step routine whose step starts at once (RO-1).
///
/// Storage (R2): the run is stored when it starts, each step's outcome as
/// the run closes it, and the run's end. Saves run one after another;
/// a failed one sets [RoutineRunView.saveFailed] and the run goes on.
///
/// Leaving the runner before the run is over (Back from a single
/// exercise) ends it early. Closing the app leaves it in progress; the
/// store closes it as unfinished on the next start (D51).
///
/// The runner enforces what the state machine cannot see (R1): a step is
/// skipped only before any of its sets ended, and [EndEarly] carries an
/// entry only while a step is coached.
class RoutineRunController extends Notifier<RoutineRunView> {
  RoutineRunController(this.request);

  final RoutineRunRequest request;

  late final RoutineRunRepository _runs;
  late final ExerciseHistoryRepository _history;
  late final DateTime Function() _clock;

  /// Kept to refresh Home's runs ([storedRunsProvider]) after a save, even
  /// one made once the runner has closed ([_leftBeforeTheEnd]).
  late final ProviderContainer _container;

  Future<void> _queue = Future.value();

  /// The stored run, once [RoutineRunRepository.startRun] returned. Read
  /// and written only inside the queue.
  int? _runId;

  /// Outcomes stored so far, in step order. Written only inside the queue.
  var _recorded = 0;

  /// The current step's stored entry, once its first set is stored.
  int? _entryId;

  /// The set save may outlive the route when Back closes a single exercise.
  Future<int?>? _pendingEntry;

  /// A step is being cut short or closed: further taps wait for it.
  var _busy = false;

  @override
  RoutineRunView build() {
    _runs = ref.read(routineRunRepositoryProvider);
    _history = ref.read(exerciseHistoryRepositoryProvider);
    _clock = ref.read(clockProvider);
    _container = ref.container;
    final routine = request.routine;
    final at = _clock();
    unawaited(
      _enqueue(() async {
        _runId = await _runs.startRun(
          routine,
          at,
          presetId: request.presetId,
          single: request.single,
        );
        _container.invalidate(storedRunsProvider);
      }),
    );
    ref.onDispose(() => unawaited(_leftBeforeTheEnd()));
    var run = RoutineRun(routine);
    // RO-1: a single exercise has no change-over.
    if (request.single) run = run.on(const StartStep());
    _run = run;
    return RoutineRunView(run: run);
  }

  /// The run as [state] has it, kept here too: `state` cannot be read
  /// while the controller is disposed ([_leftBeforeTheEnd]).
  late RoutineRun _run;

  /// The step being shown: at its change-over or coached, paused or not.
  /// Null once the run is over.
  int? get currentStep => currentStepOf(_run);

  /// The [CoachingRunArgs] of step [step], shared with its `StepRun`.
  CoachingRunArgs stepArgs(int step) => coachingRunArgs(
    request.exercises[step].catalogue,
    request.exercises[step].exercise,
    request.routine.steps[step].dose,
    runKey: request,
    step: step,
  );

  /// Start now, or the change-over's countdown ended: coach the step.
  void startStep() {
    if (_run.state is! ChangeOver) return;
    _apply(const StartStep());
  }

  /// The current step's first set was stored as entry [id]. The stored
  /// run is linked to it at once, so a run closed with the app keeps it
  /// (D51).
  void _entryStored(int id) {
    if (_run.state case Exercising() || Paused(previous: Exercising())) {
      if (_entryId == id) return;
      _entryId = id;
      final step = currentStepOf(_run);
      if (step == null) return;
      unawaited(
        _enqueue(() async {
          final runId = _runId;
          // The run was not stored, or the step's outcome already was.
          if (runId == null || _recorded != step) return;
          // If this fails, the summary says saving failed, though the
          // set itself was stored.
          await _runs.linkEntry(runId, step, id);
        }),
      );
    }
  }

  /// A set of the current step ended (stored or not).
  void setEnded(Future<int?> savedEntry) {
    final step = currentStep;
    _pendingEntry = savedEntry;
    unawaited(
      savedEntry.then((id) {
        if (id != null && ref.mounted && currentStep == step) {
          _entryStored(id);
        }
      }),
    );
    if (!state.stepHasSets) state = state.copyWith(stepHasSets: true);
  }

  /// The step's last set summary was left: the step is done, or partly
  /// done if a set stopped short of its target (RO-4).
  ///
  /// Also while paused: Back on the last set summary is both the summary's
  /// Done and the runner's pause (every PopScope on the route is told), so
  /// the step still ends and the run moves on, no longer paused.
  void stepOver(StepCoachingResult result) {
    switch (_run.state) {
      case Exercising():
        _closeStep(result);
      case Paused(previous: Exercising()):
        _closeStep(result, resume: true);
      default:
    }
  }

  void pause() {
    if (_run.state case ChangeOver() || Exercising()) {
      _apply(const PauseRun());
    }
  }

  void resume() {
    if (_run.state is Paused) _apply(const ResumeRun());
  }

  /// Skip this exercise (change-over or pause sheet). Once a set of the
  /// step has ended the step cannot be skipped (R1): it ends with what was
  /// stored and the run moves on, the step partly done.
  Future<void> skip() async {
    if (_busy) return;
    final current = currentStep;
    if (current == null) return;
    final exercising = switch (_run.state) {
      Exercising() || Paused(previous: Exercising()) => true,
      _ => false,
    };
    if (!exercising) {
      _apply(const SkipStep(), resume: true);
      return;
    }
    _busy = true;
    try {
      final result = await _cutStepShort(current);
      if (!ref.mounted) return;
      if (state.stepHasSets) {
        _closeStep((
          saved: result.saved,
          entryId: result.entryId,
          complete: false,
        ), resume: true);
      } else {
        _apply(const SkipStep(), resume: true);
      }
    } finally {
      _busy = false;
    }
  }

  /// End routine, after the user confirmed it: the remaining steps are not
  /// reached. While a step is coached, it is partly done with what was
  /// stored.
  Future<void> endEarly() async {
    if (_busy || _run.isOver) return;
    final current = currentStep;
    if (current == null) return;
    switch (_run.state) {
      case Exercising() || Paused(previous: Exercising()):
        _busy = true;
        try {
          final result = await _cutStepShort(current);
          if (!ref.mounted) return;
          _apply(EndEarly(entryId: result.entryId));
        } finally {
          _busy = false;
        }
      default:
        _apply(EndEarly());
    }
  }

  /// Finishes the current step's coaching (its entry, if any) before the
  /// run moves on without it.
  Future<StepCoachingResult> _cutStepShort(int step) async {
    final result = await ref
        .read(coachingRunProvider(stepArgs(step)).notifier)
        .finish();
    if (!result.saved && ref.mounted) {
      state = state.copyWith(saveFailed: true);
    }
    return result;
  }

  void _closeStep(StepCoachingResult result, {bool resume = false}) {
    if (!result.saved) state = state.copyWith(saveFailed: true);
    final event = switch (result.entryId) {
      final id? => StepDone(entryId: id, complete: result.complete),
      // No entry to name: every set was stopped before anything was done
      // (not stored, developer's decision 10 Dec), or every save failed
      // (then saveFailed is set above and the summary says so). The run
      // has no "partly done without an entry" short of ending; it moves on
      // with the step skipped.
      null => const SkipStep(),
    };
    _apply(event, resume: resume);
  }

  /// Sends [event] to the run (after [ResumeRun] if [resume] and paused),
  /// and stores what it decided.
  void _apply(RunEvent event, {bool resume = false}) {
    var run = _run;
    if (resume && run.state is Paused) run = run.on(const ResumeRun());
    final next = run.on(event);
    final stepChanged = currentStepOf(next) != currentStepOf(_run);
    _run = next;
    if (stepChanged) {
      _entryId = null;
      _pendingEntry = null;
    }
    final at = _clock();
    state = RoutineRunView(
      run: next,
      stepHasSets: stepChanged ? false : state.stepHasSets,
      saveFailed: state.saveFailed,
      finishedAt: next.isOver ? at : null,
    );
    _store(next, at);
    if (next.isOver && !request.single) unawaited(_readSummary(next));
  }

  /// The step [run] is at (change-over or coached, paused or not), or
  /// null once it is over.
  static int? currentStepOf(RoutineRun run) => switch (run.state) {
    ChangeOver(:final step) || Exercising(:final step) => step,
    Paused(previous: ChangeOver(:final step)) => step,
    Paused(previous: Exercising(:final step)) => step,
    _ => null,
  };

  /// Stores the outcomes [run] decided since the last save, in step order,
  /// and its end once it is over.
  void _store(RoutineRun run, DateTime at) {
    final outcomes = run.outcomes;
    final over = run.state;
    unawaited(
      _enqueue(() async {
        final id = _runId;
        // The run was not stored: the screen already says so.
        if (id == null) return;
        while (_recorded < outcomes.length) {
          final outcome = outcomes[_recorded];
          if (outcome == null) break;
          await _runs.recordStep(id, _recorded, outcome);
          _recorded++;
        }
        switch (over) {
          case RunFinished():
            await _runs.finishRun(id, at);
            _container.invalidate(storedRunsProvider);
          case RunEndedEarly():
            await _runs.endEarly(id, at);
            _container.invalidate(storedRunsProvider);
          default:
        }
      }),
    );
  }

  Future<void> _readSummary(RoutineRun run) async {
    var entries = <int, ExerciseEntry>{};
    try {
      // After the step saves already asked for (the last step's entry).
      await _queue;
      entries = {for (final e in await _history.entries()) e.id: e};
    } on Object catch (_) {
      if (ref.mounted) state = state.copyWith(saveFailed: true);
    }
    if (!ref.mounted) return;
    state = state.copyWith(
      summary: RoutineRunSummary.of(
        request.routine,
        run.outcomes,
        entries: entries,
      ),
    );
  }

  /// The runner closed before the run was over (Back from a single
  /// exercise): the run ends early, with what the current step stored.
  /// Its entry stays unfinished, as a step left mid-way does (M6).
  Future<void> _leftBeforeTheEnd() async {
    final run = _run;
    if (run.isOver) return;
    final at = _clock();
    final exercising = switch (run.state) {
      Exercising() || Paused(previous: Exercising()) => true,
      _ => false,
    };
    final entryId = exercising ? _entryId ?? await _pendingEntry : null;
    _store(run.on(EndEarly(entryId: entryId)), at);
  }

  Future<void> _enqueue(Future<void> Function() job) =>
      _queue = _queue.then((_) async {
        try {
          await job();
        } on Exception {
          _failed();
        } on ArgumentError {
          // The store refused the call (e.g. a run it does not have).
          _failed();
        } on Object catch (e, stack) {
          _failed();
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: e,
              stack: stack,
              library: 'routine run',
              context: ErrorDescription('while saving the run'),
            ),
          );
        }
      });

  void _failed() {
    if (ref.mounted) state = state.copyWith(saveFailed: true);
  }
}
