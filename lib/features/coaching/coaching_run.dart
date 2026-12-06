import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/exercise_history_repository.dart';
import '../history/history_providers.dart';

/// Where a coaching run is (M9): which set, and whether it is resting
/// before the next one.
@immutable
final class CoachingRunState {
  const CoachingRunState({
    required this.totalSets,
    this.setNumber = 1,
    this.resting = false,
    this.rating,
    this.saveFailed = false,
  });

  /// Sets in this run, from the exercise's set level when the run started
  /// (D30, RE-6). It does not change during the run.
  final int totalSets;

  /// The set being coached or summarised, from 1.
  final int setNumber;

  /// Between sets: the rest countdown is showing (camera off).
  final bool resting;

  /// The answer to "How did that feel?" (D30), if given.
  final FeelRating? rating;

  /// Something in this run could not be stored. The screen still shows
  /// the results; History does not have them.
  final bool saveFailed;

  bool get isLastSet => setNumber >= totalSets;

  CoachingRunState copyWith({
    int? setNumber,
    bool? resting,
    FeelRating? rating,
    bool? saveFailed,
  }) => CoachingRunState(
    totalSets: totalSets,
    setNumber: setNumber ?? this.setNumber,
    resting: resting ?? this.resting,
    rating: rating ?? this.rating,
    saveFailed: saveFailed ?? this.saveFailed,
  );

  @override
  bool operator ==(Object other) =>
      other is CoachingRunState &&
      other.totalSets == totalSets &&
      other.setNumber == setNumber &&
      other.resting == resting &&
      other.rating == rating &&
      other.saveFailed == saveFailed;

  @override
  int get hashCode =>
      Object.hash(totalSets, setNumber, resting, rating, saveFailed);
}

/// What a run needs to know about its exercise.
typedef CoachingRunArgs = ({
  String exerciseId,
  String exerciseName,
  int totalSets,
});

final coachingRunProvider = NotifierProvider.autoDispose
    .family<CoachingRunController, CoachingRunState, CoachingRunArgs>(
      CoachingRunController.new,
    );

/// Runs the sets of one exercise and stores them as one History entry
/// (M9, HE-1, D43(e)): set 1 → set summary → rest → set 2 → final summary.
///
/// Storage (M6): the entry is stored when the first set ends
/// ([ExerciseHistoryRepository.startEntry]), so a run left during its first
/// set leaves nothing; later sets are added when they end; the other side
/// of a per-side set when the user reports it (D29); the rating when given;
/// and the entry is finished when the user leaves the final summary. A run
/// left before that stays unfinished.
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

  DateTime? _setStartedAt;
  bool _finishing = false;
  bool _anyFailed = false;

  @override
  CoachingRunState build() {
    _repository = ref.read(exerciseHistoryRepositoryProvider);
    _clock = ref.read(clockProvider);
    _setStartedAt = _clock();
    return CoachingRunState(totalSets: args.totalSets);
  }

  /// The set being shown started now: its coaching screen opened.
  void setStarted() => _setStartedAt = _clock();

  /// The coached part of the current set ended (for a per-side exercise,
  /// its coached side: [coachedSide], D29). Stores it.
  Future<void> setEnded(ExerciseSummary summary, {Side? coachedSide}) {
    final now = _clock();
    final set = CompletedSet.of(
      summary,
      exerciseName: args.exerciseName,
      startedAt: _setStartedAt ?? now,
      finishedAt: now,
      coachedSide: coachedSide,
    );
    final first = state.setNumber == 1;
    return _enqueue(() async {
      _lastSetStored = false;
      if (first) {
        _entryId = await _repository.startEntry(set);
      } else {
        final id = _entryId;
        // The first set was not stored: the run already says so.
        if (id == null) return;
        await _repository.addSet(id, set);
      }
      _lastSetStored = true;
    });
  }

  /// The user reported the other side of the per-side set just stored
  /// (D29). Done is stored with the set; Skip stores nothing, as before M9
  /// (developer's decision, 6 Dec), so a skipped side reads "not recorded".
  Future<void> otherSide(SelfReportedSide other) {
    if (!other.done) return _queue;
    return _enqueue(() async {
      final id = _entryId;
      // The coached side was not stored: the run already says so.
      if (id == null || !_lastSetStored) return;
      await _repository.addOtherSide(id, other);
    });
  }

  /// "How did that feel?" (D30). May be changed before leaving; the last
  /// answer is stored.
  Future<void> rate(FeelRating rating) {
    if (state.rating == rating) return _queue;
    state = state.copyWith(rating: rating);
    return _enqueue(() async {
      final id = _entryId;
      if (id == null) return;
      await _repository.rateEntry(id, rating);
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

  /// The user left the final summary: the entry is finished. Completes
  /// once every save of the run has been tried, with whether all of them
  /// worked.
  Future<bool> finish() async {
    if (!_finishing) {
      _finishing = true;
      final at = _clock();
      await _enqueue(() async {
        final id = _entryId;
        if (id == null) return;
        await _repository.finishEntry(id, at);
      });
    } else {
      await _queue;
    }
    return !_anyFailed;
  }

  Future<void> _enqueue(Future<void> Function() job) =>
      _queue = _queue.then((_) async {
        try {
          await job();
          // History reads the store again, even if the run is left before
          // its end (a run left during the rest or set 2 stays unfinished).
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
