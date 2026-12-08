import 'package:coach_core/coach_core.dart';

/// The user's own routines (D51, RO-2): a name and ordered steps, each an
/// exercise with its dose (D52). Presets ship with the app and are never
/// stored here (RO-3). Providers depend on this interface, never on a
/// concrete store (D24, NF-4).
///
/// Delete-all is on `UserDataStore`, which owns this repository (HE-3).
abstract interface class RoutineRepository {
  /// Every stored routine, most recently saved or renamed first (then the
  /// newest id first).
  Future<List<Routine>> list();

  /// The routine stored as [id], or null.
  Future<Routine?> get(int id);

  /// Stores [routine] at [at] and returns its id (above 0). A routine with
  /// id 0 is added; otherwise the stored routine of that id gets
  /// [routine]'s name and steps.
  ///
  /// Throws [ArgumentError] if [routine] is a preset, its id is not a
  /// stored routine, or [at] is before the stored routine was created.
  Future<int> save(Routine routine, DateTime at);

  /// Renames routine [id] at [at]. [name] is trimmed. Throws
  /// [ArgumentError] if [id] is not stored, the name is not allowed
  /// ([Routine.maxNameLength]), or [at] is before the routine was created.
  Future<void> rename(int id, String name, DateTime at);

  /// Deletes routine [id] and its steps. Its runs are kept with the name
  /// they were started under (RoutineRunRepository). Throws
  /// [ArgumentError] if [id] is not stored.
  Future<void> delete(int id);
}

/// [RoutineRepository] in memory, inside `InMemoryUserDataStore`.
final class InMemoryRoutines implements RoutineRepository {
  final _routines = <int, _StoredRoutine>{};
  var _nextId = 1;

  /// Forgets every routine (HE-3).
  void clear() => _routines.clear();

  @override
  Future<List<Routine>> list() async {
    final all = _routines.values.toList()
      ..sort(
        (a, b) => a.updatedAtUs != b.updatedAtUs
            ? b.updatedAtUs.compareTo(a.updatedAtUs)
            : b.routine.id.compareTo(a.routine.id),
      );
    return [for (final r in all) r.routine];
  }

  @override
  Future<Routine?> get(int id) async => _routines[id]?.routine;

  @override
  Future<int> save(Routine routine, DateTime at) async {
    if (routine.isPreset) {
      throw ArgumentError.value(routine, 'routine', 'presets are not stored');
    }
    final us = at.microsecondsSinceEpoch;
    if (routine.id == 0) {
      final id = _nextId++;
      _routines[id] = _StoredRoutine(routine.copyWith(id: id), us, us);
      return id;
    }
    final stored = _stored(routine.id);
    _checkNotBefore(stored, us, at);
    _routines[routine.id] = _StoredRoutine(routine, stored.createdAtUs, us);
    return routine.id;
  }

  @override
  Future<void> rename(int id, String name, DateTime at) async {
    final stored = _stored(id);
    final renamed = stored.routine.copyWith(name: name);
    final us = at.microsecondsSinceEpoch;
    _checkNotBefore(stored, us, at);
    _routines[id] = _StoredRoutine(renamed, stored.createdAtUs, us);
  }

  @override
  Future<void> delete(int id) async {
    _stored(id);
    _routines.remove(id);
  }

  _StoredRoutine _stored(int id) =>
      _routines[id] ?? (throw ArgumentError.value(id, 'id', 'unknown'));

  static void _checkNotBefore(_StoredRoutine stored, int us, DateTime at) {
    if (us < stored.createdAtUs) {
      throw ArgumentError.value(at, 'at', 'before the routine was created');
    }
  }
}

final class _StoredRoutine {
  _StoredRoutine(this.routine, this.createdAtUs, this.updatedAtUs);
  final Routine routine;
  final int createdAtUs;
  final int updatedAtUs;
}
