import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'exercise_history_repository.dart';
import 'routine_repository.dart';
import 'routine_run_repository.dart';
import 'user_data_store.dart';

/// Where the user's exercise history is stored. Overridden at start-up with
/// the device database (D24); widget tests use [InMemoryUserDataStore].
final userDataStoreProvider = Provider<UserDataStore>(
  (ref) => throw UnimplementedError('userDataStoreProvider not set'),
);

/// Exercise entries and per-exercise set levels of the v0.4 flow (D40,
/// D43(e)).
final exerciseHistoryRepositoryProvider = Provider<ExerciseHistoryRepository>(
  (ref) => ref.watch(userDataStoreProvider).exerciseHistory,
);

/// The user's own routines (D51, RO-2).
final routineRepositoryProvider = Provider<RoutineRepository>(
  (ref) => ref.watch(userDataStoreProvider).routines,
);

/// Routine runs with their step outcomes (D51, RO-4).
final routineRunRepositoryProvider = Provider<RoutineRunRepository>(
  (ref) => ref.watch(userDataStoreProvider).routineRuns,
);

/// The current time. Overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// What was stored when the app started, read before the first frame.
final class StoredAtStart {
  const StoredAtStart({this.notSaved = false});

  /// The device database could not be opened: nothing done in this run
  /// outlives it, and home says so.
  final bool notSaved;
}

/// Read once in `main` and overridden there.
final initialStoredDataProvider = Provider<StoredAtStart>(
  (ref) => const StoredAtStart(),
);

/// [initialStoredDataProvider]. Delete-all leaves it as it is: whether the
/// database could be opened does not change.
final storedAtStartProvider = Provider<StoredAtStart>(
  (ref) => ref.watch(initialStoredDataProvider),
);

/// Every stored exercise entry, newest first (HE-1, D43(e)). The History
/// screen lists them; M10 rebuilds that screen.
final exerciseEntriesProvider = FutureProvider<List<ExerciseEntry>>(
  (ref) => ref.watch(exerciseHistoryRepositoryProvider).entries(),
);

/// The user's saved routines, most recently saved first (RO-2, R4). The
/// routine builder invalidates it after a save or delete, and delete-all
/// after clearing the store.
final savedRoutinesProvider = FutureProvider<List<Routine>>(
  (ref) => ref.watch(routineRepositoryProvider).list(),
);

/// Every stored run, newest first (RO-4): Home's week strip, session count
/// and routine card (R4). The runner invalidates it when a run starts and
/// ends, and delete-all after clearing the store.
final storedRunsProvider = FutureProvider<List<StoredRun>>(
  (ref) => ref.watch(routineRunRepositoryProvider).runs(),
);
