import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/exercise_history_repository.dart';
import '../history/history_providers.dart';

/// Where the coaching of one routine step is (M9, R3): which set, and
/// whether it is resting before the next one.
@immutable
final class CoachingRunState {
  const CoachingRunState({
    required this.totalSets,
    this.setNumber = 1,
    this.resting = false,
    this.saveFailed = false,
  });

  /// Sets in this step, from its dose (D52). It does not change.
  final int totalSets;

  /// The set being coached or summarised, from 1.
  final int setNumber;

  /// Between sets: the rest countdown is showing (camera off).
  final bool resting;

  /// Something in this step could not be stored. The screen still shows
  /// the results; History does not have them.
  final bool saveFailed;

  bool get isLastSet => setNumber >= totalSets;

  CoachingRunState copyWith({
    int? setNumber,
    bool? resting,
    bool? saveFailed,
  }) => CoachingRunState(
    totalSets: totalSets,
    setNumber: setNumber ?? this.setNumber,
    resting: resting ?? this.resting,
    saveFailed: saveFailed ?? this.saveFailed,
  );

  @override
  bool operator ==(Object other) =>
      other is CoachingRunState &&
      other.totalSets == totalSets &&
      other.setNumber == setNumber &&
      other.resting == resting &&
      other.saveFailed == saveFailed;

  @override
  int get hashCode => Object.hash(totalSets, setNumber, resting, saveFailed);
}

/// What a step's coaching needs to know: its exercise and dose, whether
/// the exercise is per side (the catalogue's `perSide`) with its coaching
/// data ([exercise], for its coached sides, R6), and which run and step it
/// belongs to ([runKey], [step]), so two steps of the same exercise never
/// share a controller.
typedef CoachingRunArgs = ({
  String exerciseId,
  String exerciseName,
  Dose dose,
  bool perSide,
  ExerciseDefinition exercise,
  Object runKey,
  int step,
});

/// How a step's coaching ended, once every save was tried ([saved]).
/// [entryId] is the stored entry, or null if no set was stored. [complete]
/// is true when every set reached its target reps or hold time on every
/// coached side (R6) and, for a per-side exercise with a self-paced side,
/// that side of every set was reported done (RO-4, [SetSides]).
typedef StepCoachingResult = ({bool saved, int? entryId, bool complete});

final coachingRunProvider = NotifierProvider.autoDispose
    .family<CoachingRunController, CoachingRunState, CoachingRunArgs>(
      CoachingRunController.new,
    );

/// Runs the sets of one routine step and stores them as one History entry
/// (M9, HE-1, D43(e)): set 1 → set summary → rest → set 2 → … → the last
/// set's summary.
///
/// Storage (M6): the entry is stored when the first set with something
/// done ends ([ExerciseHistoryRepository.startEntry]), so a step left
/// during its first set leaves nothing; a set of an exercise without sides
/// stopped before its first rep or hold is never stored (developer's
/// decision, 10 Dec; a per-side set is stored as before, D29); later sets
/// are added when they end; a second
/// coached side when it ends (R6); the other side of a per-side set when
/// the user reports it (D29); and the entry is finished by [finish]. A
/// step left before that stays unfinished.
///
/// Saves run one after another in the order they were asked for. A failed
/// save sets [CoachingRunState.saveFailed]; what is on screen stays.
class CoachingRunController extends Notifier<CoachingRunState> {
  CoachingRunController(this.args);

  final CoachingRunArgs args;

  late final ExerciseHistoryRepository _repository;
  late final DateTime Function() _clock;

  Future<void> _queue = Future.value();

  /// The stored entry, once [ExerciseHistoryRepository.startEntry]
  /// returned. Read and written only inside the queue.
  int? _entryId;

  /// The last set asked for was stored, so its other side has a set to
  /// join. Read and written only inside the queue.
  bool _lastSetStored = false;

  /// The entry was asked for (its first stored set), whether or not that
  /// save worked. Read and written only inside the queue.
  bool _entryRequested = false;

  DateTime? _setStartedAt;
  Future<StepCoachingResult>? _finishing;
  bool _anyFailed = false;

  /// How each set's sides are done (R6), and the sets ended so far, as
  /// stored or asked to be, for [finish] to judge.
  late final SetSides _sides;
  final _sets = <CompletedSet>[];

  @override
  CoachingRunState build() {
    _sides = SetSides.of(args.exercise, perSide: args.perSide);
    _repository = ref.read(exerciseHistoryRepositoryProvider);
    _clock = ref.read(clockProvider);
    _setStartedAt = _clock();
    return CoachingRunState(totalSets: args.dose.sets);
  }

  /// The stored entry, once the first set's save has returned; null
  /// before that, or if it failed.
  int? get entryId => _entryId;

  /// The set being shown started now: its coaching screen opened.
  void setStarted() => _setStartedAt = _clock();

  /// The coached part of the current set ended (for a per-side exercise,
  /// its first coached side: [coachedSide], D29, R6). Stores it.
  Future<void> setEnded(ExerciseSummary summary, {Side? coachedSide}) {
    final now = _clock();
    final set = CompletedSet.of(
      summary,
      exerciseName: args.exerciseName,
      startedAt: _setStartedAt ?? now,
      finishedAt: now,
      coachedSide: coachedSide,
    );
    _sets.add(set);
    return _enqueue(() async {
      _lastSetStored = false;
      // Nothing done in a set without sides: not stored, so History never
      // lists a set stopped before its first rep (developer's decision,
      // 10 Dec). A per-side set is stored as before (D29, M10).
      if (set.isEmpty && set.coachedSide == null) return;
      await _store(set);
    });
  }

  /// Stores [set]: the entry with it as its first set, or one more set.
  /// Runs inside the queue.
  Future<void> _store(CompletedSet set) async {
    if (!_entryRequested) {
      _entryRequested = true;
      _entryId = await _repository.startEntry(set);
    } else {
      final id = _entryId;
      // The first stored set failed: the run already says so.
      if (id == null) return;
      await _repository.addSet(id, set);
    }
    _lastSetStored = true;
  }

  /// The second coached side ([coachedSide]) of the set just stored ended
  /// (R6, D53). Stored with that set. Its start is taken as the end of the
  /// first side: the change-over between them belongs to the set.
  Future<void> secondSideEnded(ExerciseSummary summary, Side coachedSide) {
    if (_sets.isEmpty) return Future.value();
    final now = _clock();
    final second = CompletedSet.of(
      summary,
      exerciseName: args.exerciseName,
      startedAt: _sets.last.finishedAt,
      finishedAt: now,
      coachedSide: coachedSide,
    );
    _sets.last = _sets.last.withSecondSide(second);
    return _enqueue(() async {
      final id = _entryId;
      // The first side was not stored: the run already says so.
      if (id == null || !_lastSetStored) return;
      await _repository.addSecondSide(id, second);
    });
  }

  /// The user reported the other side of the per-side set just stored
  /// (D29). Done and Skip are both stored with the set (developer's
  /// decision, M10), so History tells a skipped side from one never
  /// answered ("not recorded").
  Future<void> otherSide(SelfReportedSide other) {
    if (_sets.isEmpty) return Future.value();
    _sets.last = _sets.last.withOtherSide(other);
    return _enqueue(() async {
      final id = _entryId;
      // The coached side was not stored: the run already says so.
      if (id == null || !_lastSetStored) return;
      await _repository.addOtherSide(id, other);
    });
  }

  /// The user left the summary of a set that is not the last: rest.
  void startRest() {
    if (state.isLastSet || state.resting) return;
    state = state.copyWith(resting: true);
  }

  /// The rest ended (countdown or Start now): the next set.
  void endRest() {
    if (!state.resting) return;
    state = state.copyWith(resting: false, setNumber: state.setNumber + 1);
  }

  /// The step is over: after the last set's summary, or cut short (pause
  /// sheet, end routine, leaving). The entry, if any, is finished. Completes
  /// once every save of the step has been tried. Called again, it returns
  /// the same result.
  Future<StepCoachingResult> finish() => _finishing ??= () async {
    final at = _clock();
    await _enqueue(() async {
      final id = _entryId;
      if (id == null) return;
      await _repository.finishEntry(id, at);
    });
    return (
      saved: !_anyFailed,
      entryId: _entryId,
      complete:
          _sets.length >= args.dose.sets &&
          _sets.every((s) => _sides.reachedTarget(s, args.dose)) &&
          _entryId != null &&
          !_anyFailed,
    );
  }();

  Future<void> _enqueue(Future<void> Function() job) =>
      _queue = _queue.then((_) async {
        try {
          await job();
          // History reads the store again, even if the step is left before
          // its end (a step left during the rest or set 2 stays unfinished).
          if (ref.mounted) ref.invalidate(exerciseEntriesProvider);
        } on Exception {
          _failed();
        } on ArgumentError {
          // The store refused the call (e.g. an entry it does not have).
          _failed();
        } on Object catch (e, stack) {
          // A bug: reported, not hidden, but it must not block the rest of
          // the queue or keep the user on the final summary.
          _failed();
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: e,
              stack: stack,
              library: 'coaching run',
              context: ErrorDescription('while saving the run'),
            ),
          );
        }
      });

  void _failed() {
    _anyFailed = true;
    if (ref.mounted) state = state.copyWith(saveFailed: true);
  }
}
