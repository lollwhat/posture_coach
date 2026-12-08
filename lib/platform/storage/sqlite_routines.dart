import 'package:coach_core/coach_core.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/history/routine_repository.dart';

/// [RoutineRepository] on the `routines` and `routine_steps` tables of
/// `SqliteUserDataStore` (schema 9, D51), in the same database, so
/// delete-all clears it with everything else (HE-3).
final class SqliteRoutines implements RoutineRepository {
  SqliteRoutines(this._db);

  final Database _db;

  @override
  Future<List<Routine>> list() => _db.transaction(
    (txn) async => _read(
      txn,
      await txn.query('routines', orderBy: 'updated_at_us DESC, id DESC'),
      'SELECT id FROM routines',
      const [],
    ),
  );

  @override
  Future<Routine?> get(int id) => _db.transaction((txn) => _get(txn, id));

  static Future<Routine?> _get(Transaction txn, int id) async => (await _read(
    txn,
    await txn.query('routines', where: 'id = ?', whereArgs: [id]),
    'SELECT ?',
    [id],
  )).firstOrNull;

  @override
  Future<int> save(Routine routine, DateTime at) async {
    if (routine.isPreset) {
      throw ArgumentError.value(routine, 'routine', 'presets are not stored');
    }
    final us = at.microsecondsSinceEpoch;
    return _db.transaction((txn) async {
      final int id;
      if (routine.id == 0) {
        id = await txn.insert('routines', {
          'name': routine.name,
          'created_at_us': us,
          'updated_at_us': us,
        });
      } else {
        id = routine.id;
        await _touch(txn, id, {'name': routine.name}, us, at);
        await txn.delete(
          'routine_steps',
          where: 'routine_id = ?',
          whereArgs: [id],
        );
      }
      final batch = txn.batch();
      for (final (i, step) in routine.steps.indexed) {
        batch.insert('routine_steps', {
          'routine_id': id,
          'position': i,
          'exercise_id': step.exerciseId,
          ...doseColumns(step.dose),
        });
      }
      await batch.commit(noResult: true);
      return id;
    });
  }

  @override
  Future<void> rename(int id, String name, DateTime at) =>
      _db.transaction((txn) async {
        final stored = await _get(txn, id);
        if (stored == null) throw ArgumentError.value(id, 'id', 'unknown');
        final renamed = stored.copyWith(name: name);
        await _touch(
          txn,
          id,
          {'name': renamed.name},
          at.microsecondsSinceEpoch,
          at,
        );
      });

  @override
  Future<void> delete(int id) async {
    // Steps go with it (ON DELETE CASCADE); runs keep their name and lose
    // the routine id (ON DELETE SET NULL).
    final deleted = await _db.delete(
      'routines',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (deleted == 0) throw ArgumentError.value(id, 'id', 'unknown');
  }

  /// Updates routine [id] with [values] at [us]. Throws [ArgumentError] if
  /// it is not stored or [us] is before it was created.
  static Future<void> _touch(
    Transaction txn,
    int id,
    Map<String, Object?> values,
    int us,
    DateTime at,
  ) async {
    final rows = await txn.query(
      'routines',
      columns: ['created_at_us'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) throw ArgumentError.value(id, 'id', 'unknown');
    if (us < (rows.single['created_at_us']! as int)) {
      throw ArgumentError.value(at, 'at', 'before the routine was created');
    }
    await txn.update(
      'routines',
      {...values, 'updated_at_us': us},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// The routines of [rows], in their order, with their steps. [idQuery]
  /// (with [args]) selects the ids of [rows]: a subquery rather than one
  /// bound variable per routine, since older Android SQLite allows only
  /// 999.
  static Future<List<Routine>> _read(
    Transaction txn,
    List<Map<String, Object?>> rows,
    String idQuery,
    List<Object?> args,
  ) async {
    if (rows.isEmpty) return const [];
    final steps = await txn.query(
      'routine_steps',
      where: 'routine_id IN ($idQuery)',
      whereArgs: args,
      orderBy: 'routine_id, position',
    );
    final byRoutine = <int, List<RoutineStep>>{};
    for (final s in steps) {
      (byRoutine[s['routine_id']! as int] ??= []).add(
        RoutineStep(exerciseId: s['exercise_id']! as String, dose: readDose(s)),
      );
    }
    return [
      for (final r in rows)
        Routine(
          id: r['id']! as int,
          name: r['name']! as String,
          steps: byRoutine[r['id']! as int] ?? const [],
        ),
    ];
  }
}

/// [dose] as the dose columns of `routine_steps` and `run_steps`.
Map<String, Object?> doseColumns(Dose dose) => {
  'sets': dose.sets,
  'reps': dose.reps,
  'hold_seconds': dose.holdSeconds,
  'rest_seconds': dose.restSeconds,
};

/// The [Dose] in [row]'s dose columns ([doseColumns]).
Dose readDose(Map<String, Object?> row) => Dose(
  sets: row['sets']! as int,
  reps: row['reps'] as int?,
  holdSeconds: row['hold_seconds'] as int?,
  restSeconds: row['rest_seconds']! as int,
);
