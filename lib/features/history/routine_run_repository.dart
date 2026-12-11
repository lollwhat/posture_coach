import 'package:coach_core/coach_core.dart';

import 'exercise_history_repository.dart';
import 'routine_repository.dart';

/// How a stored run ended (D51).
enum RunStatus {
  /// Started and not yet over: the run is going on now.
  inProgress,

  /// Every step was done, partly done or skipped ([RunFinished]).
  finished,

  /// The user ended it before its last step was over ([RunEndedEarly]).
  endedEarly,

  /// The app was closed mid-run (D51) and the run was closed when the app
  /// next started. It has no finish time.
  unfinished,
}

/// One step of a stored run: the exercise and the dose it was run at, and
/// how it turned out.
final class StoredRunStep {
  StoredRunStep({required this.step, this.outcome, this.entry});

  /// The exercise and the dose used, as they were when the run started.
  final RoutineStep step;

  /// Null only while the run is in progress and the step is not over.
  final StepOutcome? outcome;

  /// The stored exercise entry the step made ([StepOutcome.entryId]), or
  /// null if it made none.
  final ExerciseEntry? entry;

  @override
  String toString() => 'StoredRunStep($step, $outcome, entry ${entry?.id})';
}

/// One stored run of a routine, a preset or a single exercise (D51, RO-4).
final class StoredRun {
  StoredRun({
    required this.id,
    this.routineId,
    this.presetId,
    required this.routineName,
    required this.startedAt,
    this.finishedAt,
    required this.status,
    required List<StoredRunStep> steps,
    this.single = false,
  }) : steps = List.unmodifiable(steps);

  final int id;

  /// The stored routine that was run; null for a preset, a single exercise,
  /// or a routine deleted since.
  final int? routineId;

  /// The preset that was run, or null.
  final String? presetId;

  /// The routine's name when the run started; kept when the routine is
  /// renamed or deleted.
  final String routineName;

  final DateTime startedAt;

  /// When it finished or was ended early; null while in progress and for
  /// an unfinished run.
  final DateTime? finishedAt;

  final RunStatus status;

  /// In step order. Unmodifiable.
  final List<StoredRunStep> steps;

  /// A single exercise started on its own (RO-1), stored as a one-step run
  /// (D51); false for a routine or preset, one-step or not (D57).
  final bool single;

  @override
  String toString() =>
      'StoredRun($id, "$routineName", ${status.name}, '
      '${single ? 'single, ' : ''}$steps)';
}

/// Whether History's Routines view lists [run] (R5): a routine, not a
/// single exercise (D57: a single exercise is in the Exercises view only),
/// over, and at least one set was saved (developer's decision, 9 Dec:
/// hide, not delete). A step's entry always holds a set, so a run counts once a step
/// has one. A set cut off mid-set (End routine, leaving or closing the
/// app) is never saved. Hidden runs stay stored; since 10 Dec Home counts
/// only the runs this lists too (developer's decision).
bool shownInHistory(StoredRun run) =>
    !run.single &&
    run.status != RunStatus.inProgress &&
    run.steps.any((s) => s.entry != null);

/// Routine runs (D51, RO-4): one row per run, with each step's dose and
/// outcome ([StepOutcome]) and the exercise entry it made. Providers depend
/// on this interface, never on a concrete store (D24, NF-4).
///
/// Steps are given their outcomes in order, as [RoutineRun] closes them.
///
/// Delete-all is on `UserDataStore`, which owns this repository (HE-3).
abstract interface class RoutineRunRepository {
  /// Stores a new run of [routine] started at [at], each step with its dose
  /// and no outcome yet, and returns its id (above 0). [presetId] names the
  /// preset run; give it exactly when [routine] is a preset. A routine with
  /// id 0 that is not a preset is a single exercise or an unsaved routine.
  ///
  /// Throws [ArgumentError] if [routine]'s id is not a stored routine, or
  /// [presetId] is empty, given for a routine that is not a preset, or
  /// missing for a preset. [single] marks a single exercise started on its
  /// own (RO-1, D57); it needs a one-step routine with id 0 and no preset,
  /// or throws [ArgumentError].
  Future<int> startRun(
    Routine routine,
    DateTime at, {
    String? presetId,
    bool single = false,
  });

  /// Stores [outcome] for step [step] (0-based) of run [runId].
  ///
  /// Throws [ArgumentError] if the run does not exist or is over, [step] is
  /// not its first step without an outcome, or the outcome's entry is not a
  /// stored entry of the step's exercise.
  Future<void> recordStep(int runId, int step, StepOutcome outcome);

  /// The first set of step [step] (0-based) of run [runId] was stored as
  /// entry [entryId]: the step is linked to it before it has an outcome,
  /// so [closeUnfinished] keeps the entry if the app is closed mid-step.
  /// [recordStep] then stores the step's outcome with its own entry.
  ///
  /// Throws [ArgumentError] as [recordStep] does for its step and entry.
  Future<void> linkEntry(int runId, int step, int entryId);

  /// Marks run [runId] finished at [at]. Throws [ArgumentError] if the run
  /// does not exist or is over, a step has no outcome, or [at] is before
  /// the run started.
  Future<void> finishRun(int runId, DateTime at);

  /// Marks run [runId] ended early at [at]; every step still without an
  /// outcome is not reached. Record the current step's outcome first if it
  /// was started. Throws [ArgumentError] as [finishRun] does, apart from
  /// the outcome check.
  Future<void> endEarly(int runId, DateTime at);

  /// Closes every run still in progress as [RunStatus.unfinished]: the app
  /// was closed mid-run (D51). The first step without an outcome becomes
  /// partly done, with the entry [linkEntry] gave it, and every later one
  /// not reached. Returns how many runs
  /// were closed. The SQLite store calls it when it opens, on app start.
  Future<int> closeUnfinished();

  /// Every run with its steps and their entries, newest first (by start
  /// time, then id).
  Future<List<StoredRun>> runs();
}

/// [RoutineRunRepository] in memory, inside `InMemoryUserDataStore`. Reads
/// entries from [history] and checks routine ids against [routines].
final class InMemoryRoutineRuns implements RoutineRunRepository {
  InMemoryRoutineRuns(this._history, this._routines);

  final ExerciseHistoryRepository _history;
  final RoutineRepository _routines;
  final _runs = <int, _StoredRun>{};
  var _nextId = 1;

  /// Forgets every run (HE-3).
  void clear() => _runs.clear();

  @override
  Future<int> startRun(
    Routine routine,
    DateTime at, {
    String? presetId,
    bool single = false,
  }) async {
    checkPresetId(routine, presetId);
    checkSingle(routine, single: single);
    if (routine.id != 0 && await _routines.get(routine.id) == null) {
      throw ArgumentError.value(routine.id, 'routine.id', 'not stored');
    }
    final id = _nextId++;
    _runs[id] = _StoredRun(
      id: id,
      routineId: routine.id == 0 ? null : routine.id,
      presetId: presetId,
      routineName: routine.name,
      startedAtUs: at.microsecondsSinceEpoch,
      steps: routine.steps,
      single: single,
    );
    return id;
  }

  @override
  Future<void> recordStep(int runId, int step, StepOutcome outcome) async {
    final run = _open(runId);
    checkNextStep(run.outcomes, step);
    if (outcome.entryId case final entryId?) {
      await _checkEntry(run, step, entryId, 'outcome.entryId');
    }
    run.outcomes[step] = outcome;
  }

  @override
  Future<void> linkEntry(int runId, int step, int entryId) async {
    final run = _open(runId);
    checkNextStep(run.outcomes, step);
    await _checkEntry(run, step, entryId, 'entryId');
    run.linked[step] = entryId;
  }

  Future<void> _checkEntry(
    _StoredRun run,
    int step,
    int entryId,
    String name,
  ) async {
    final entry = (await _history.entries())
        .where((e) => e.id == entryId)
        .firstOrNull;
    if (entry?.exerciseId != run.steps[step].exerciseId) {
      throw ArgumentError.value(
        entryId,
        name,
        'not a stored entry of ${run.steps[step].exerciseId}',
      );
    }
  }

  @override
  Future<void> finishRun(int runId, DateTime at) async {
    final run = _open(runId);
    if (run.outcomes.contains(null)) {
      throw ArgumentError.value(runId, 'runId', 'a step has no outcome');
    }
    run.finishedAtUs = _checkEnd(run.startedAtUs, at);
  }

  @override
  Future<void> endEarly(int runId, DateTime at) async {
    final run = _open(runId);
    run.finishedAtUs = _checkEnd(run.startedAtUs, at);
    run.endedEarly = true;
    _fill(run.outcomes, StepResult.notReached);
  }

  @override
  Future<int> closeUnfinished() async {
    final open = _runs.values.where((r) => !r.isOver).toList();
    for (final run in open) {
      final current = run.outcomes.indexOf(null);
      if (current >= 0) {
        run.outcomes[current] = StepOutcome(
          StepResult.partlyDone,
          entryId: run.linked[current],
        );
      }
      _fill(run.outcomes, StepResult.notReached);
      run.endedEarly = true;
    }
    return open.length;
  }

  @override
  Future<List<StoredRun>> runs() async {
    final entries = {for (final e in await _history.entries()) e.id: e};
    final all = _runs.values.toList()
      ..sort(
        (a, b) => a.startedAtUs != b.startedAtUs
            ? b.startedAtUs.compareTo(a.startedAtUs)
            : b.id.compareTo(a.id),
      );
    return [
      for (final r in all)
        StoredRun(
          id: r.id,
          // A deleted routine's runs keep its name but not its id.
          routineId: switch (r.routineId) {
            final id? when await _routines.get(id) != null => id,
            _ => null,
          },
          presetId: r.presetId,
          routineName: r.routineName,
          startedAt: DateTime.fromMicrosecondsSinceEpoch(r.startedAtUs),
          finishedAt: switch (r.finishedAtUs) {
            final us? => DateTime.fromMicrosecondsSinceEpoch(us),
            null => null,
          },
          status: runStatus(
            finished: r.finishedAtUs != null,
            endedEarly: r.endedEarly,
          ),
          single: r.single,
          steps: [
            for (final (i, s) in r.steps.indexed)
              StoredRunStep(
                step: s,
                outcome: r.outcomes[i],
                entry: entries[r.outcomes[i]?.entryId],
              ),
          ],
        ),
    ];
  }

  _StoredRun _open(int runId) {
    final run =
        _runs[runId] ?? (throw ArgumentError.value(runId, 'runId', 'unknown'));
    if (run.isOver) throw ArgumentError.value(runId, 'runId', 'already over');
    return run;
  }

  static void _fill(List<StepOutcome?> outcomes, StepResult result) {
    for (var i = 0; i < outcomes.length; i++) {
      outcomes[i] ??= StepOutcome(result);
    }
  }

  static int _checkEnd(int startedAtUs, DateTime at) {
    final us = at.microsecondsSinceEpoch;
    if (us < startedAtUs) {
      throw ArgumentError.value(at, 'at', 'before the run started');
    }
    return us;
  }
}

/// Throws [ArgumentError] unless [step] is the first index of [outcomes]
/// without an outcome: steps are recorded in order. Shared by both stores.
void checkNextStep(List<StepOutcome?> outcomes, int step) {
  if (step < 0 || step >= outcomes.length || step != outcomes.indexOf(null)) {
    throw ArgumentError.value(step, 'step', 'not the next step to record');
  }
}

/// Throws [ArgumentError] unless [presetId] is given exactly when
/// [routine] is a preset, and is not empty. Shared by both stores.
void checkPresetId(Routine routine, String? presetId) {
  if (presetId != null && presetId.isEmpty) {
    throw ArgumentError.value(presetId, 'presetId', 'empty');
  }
  if (routine.isPreset != (presetId != null)) {
    throw ArgumentError.value(
      presetId,
      'presetId',
      'give it exactly when the routine is a preset',
    );
  }
}

/// Throws [ArgumentError] if [single] is set for anything but a one-step,
/// unsaved routine that is not a preset (D57). Shared by both stores.
void checkSingle(Routine routine, {required bool single}) {
  if (single &&
      (routine.steps.length != 1 || routine.id != 0 || routine.isPreset)) {
    throw ArgumentError.value(
      routine,
      'routine',
      'a single exercise is a one-step unsaved routine',
    );
  }
}

/// The status stored as a finish time (or none) and an ended-early flag:
/// an ended-early flag without a finish time is a run closed as
/// unfinished. Shared by both stores.
RunStatus runStatus({required bool finished, required bool endedEarly}) =>
    switch ((finished, endedEarly)) {
      (false, false) => RunStatus.inProgress,
      (true, false) => RunStatus.finished,
      (true, true) => RunStatus.endedEarly,
      (false, true) => RunStatus.unfinished,
    };

final class _StoredRun {
  _StoredRun({
    required this.id,
    required this.routineId,
    required this.presetId,
    required this.routineName,
    required this.startedAtUs,
    required this.steps,
    required this.single,
  }) : outcomes = List.filled(steps.length, null),
       linked = List.filled(steps.length, null);

  final int id;
  final bool single;
  final int? routineId;
  final String? presetId;
  final String routineName;
  final int startedAtUs;
  final List<RoutineStep> steps;
  final List<StepOutcome?> outcomes;

  /// Each step's entry from [InMemoryRoutineRuns.linkEntry], before its
  /// outcome.
  final List<int?> linked;
  int? finishedAtUs;
  var endedEarly = false;

  bool get isOver => finishedAtUs != null || endedEarly;
}
