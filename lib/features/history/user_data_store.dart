import '../onboarding/settings_repository.dart';
import 'exercise_history_repository.dart';
import 'routine_repository.dart';
import 'routine_run_repository.dart';

/// Everything the app stores about the user apart from settings, in one
/// place, so it can all be deleted at once (HE-3, NF-5): the exercise
/// history (D40, D43(e)) and, since R2, the user's routines and routine
/// runs (D51). The programme and session stores of the old flow are gone
/// (D43(f)).
abstract interface class UserDataStore {
  /// Exercise entries and per-exercise set levels (D40, D43(e), D30).
  ExerciseHistoryRepository get exerciseHistory;

  /// The user's own routines (D51, RO-2).
  RoutineRepository get routines;

  /// Routine runs with their step outcomes (D51, RO-4).
  RoutineRunRepository get routineRuns;

  /// Deletes every exercise entry (with its sets, reps, form events, other
  /// sides and feel rating), every set level, routine and routine run,
  /// leaving nothing to read back.
  Future<void> deleteAll();
}

/// Keeps everything in memory. Used in tests, and as the fallback when
/// the device database cannot be opened (then nothing outlives the app).
final class InMemoryUserDataStore implements UserDataStore {
  /// [alsoDelete] runs on [deleteAll]: as the fallback, it deletes the
  /// database file that could not be opened, so delete-all still leaves
  /// nothing behind on the device (HE-3).
  InMemoryUserDataStore({this._alsoDelete});

  final Future<void> Function()? _alsoDelete;

  @override
  final InMemoryExerciseHistory exerciseHistory = InMemoryExerciseHistory();

  @override
  final InMemoryRoutines routines = InMemoryRoutines();

  @override
  late final InMemoryRoutineRuns routineRuns = InMemoryRoutineRuns(
    exerciseHistory,
    routines,
  );

  @override
  Future<void> deleteAll() async {
    await _alsoDelete?.call();
    routineRuns.clear();
    routines.clear();
    exerciseHistory.clear();
  }
}

/// Deletes everything the app stored about the user (HE-3, NF-5): exercise
/// entries, set levels, routines and routine runs in [store], and every
/// setting, including onboarding acceptance and the privacy-mode choice, in
/// [settings].
///
/// Developer fixture recordings (build-flag recording mode only) are not
/// user data and are not touched (spec 8.1).
Future<void> deleteAllUserData(
  UserDataStore store,
  SettingsRepository settings,
) async {
  await store.deleteAll();
  await settings.clear();
}
