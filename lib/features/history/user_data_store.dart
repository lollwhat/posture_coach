import '../onboarding/settings_repository.dart';
import 'exercise_history_repository.dart';

/// Everything the app stores about the user apart from settings, in one
/// place, so it can all be deleted at once (HE-3, NF-5). Since M8 that is
/// the exercise history of the v0.4 flow (D40, D43(e)); the programme and
/// session stores of the old flow are gone (D43(f)).
abstract interface class UserDataStore {
  /// Exercise entries and per-exercise set levels (D40, D43(e), D30).
  ExerciseHistoryRepository get exerciseHistory;

  /// Deletes every exercise entry (with its sets, reps, form events, other
  /// sides and feel rating) and every set level, leaving nothing to read
  /// back.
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
  Future<void> deleteAll() async {
    await _alsoDelete?.call();
    exerciseHistory.clear();
  }
}

/// Deletes everything the app stored about the user (HE-3, NF-5): exercise
/// entries and set levels in [store], and every setting, including
/// onboarding acceptance and the privacy-mode choice, in [settings].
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
