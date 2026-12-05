import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'exercise_history_repository.dart';
import 'user_data_store.dart';

/// Where programmes and sessions are stored. Overridden at start-up with
/// the device database (D24); widget tests use [InMemoryUserDataStore].
final userDataStoreProvider = Provider<UserDataStore>(
  (ref) => throw UnimplementedError('userDataStoreProvider not set'),
);

final programmeRepositoryProvider = Provider<ProgrammeRepository>(
  (ref) => ref.watch(userDataStoreProvider),
);

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => ref.watch(userDataStoreProvider),
);

/// Exercise entries and per-exercise set levels of the v0.4 flow (D40,
/// D43(e)). The programme and session providers above are no longer used
/// and go with the old storage in M8's second PR.
final exerciseHistoryRepositoryProvider = Provider<ExerciseHistoryRepository>(
  (ref) => ref.watch(userDataStoreProvider).exerciseHistory,
);

/// The current time. Overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// What was stored when the app started, read before the first frame.
final class StoredAtStart {
  const StoredAtStart({
    this.programme,
    this.latestSession,
    this.setLevel,
    this.notSaved = false,
  });

  /// The latest programme with its intake. The app reopens at this
  /// programme after the rule engine has regenerated it from the intake.
  final SavedProgramme? programme;

  /// The newest session; today's sets continue it.
  final SessionRecord? latestSession;

  /// The set level of [programme] (D30); null without a programme.
  final SetLevel? setLevel;

  /// The device database could not be opened: nothing done in this run
  /// outlives it, and home says so.
  final bool notSaved;
}

/// Read once in `main` and overridden there.
final initialStoredDataProvider = Provider<StoredAtStart>(
  (ref) => const StoredAtStart(),
);

/// [initialStoredDataProvider], until the user deletes their data.
final storedAtStartProvider =
    NotifierProvider<StoredAtStartNotifier, StoredAtStart>(
      StoredAtStartNotifier.new,
    );

class StoredAtStartNotifier extends Notifier<StoredAtStart> {
  @override
  StoredAtStart build() => ref.watch(initialStoredDataProvider);

  /// Forgets what was read at start-up (HE-3).
  void clear() => state = StoredAtStart(notSaved: state.notSaved);
}

/// Every stored exercise entry, newest first (HE-1, D43(e)). The History
/// screen lists them; M10 rebuilds that screen.
final exerciseEntriesProvider = FutureProvider<List<ExerciseEntry>>(
  (ref) => ref.watch(exerciseHistoryRepositoryProvider).entries(),
);
