import 'package:coach_core/coach_core.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/history/routine_run_repository.dart';
import 'sqlite_exercise_history.dart';
import 'sqlite_routines.dart';

/// [RoutineRunRepository] on the `routine_runs` and `run_steps` tables of
/// `SqliteUserDataStore` (schema 9, D51), in the same database, so
/// delete-all clears it with everything else (HE-3).
///
/// Holds names, doses, outcomes and entry ids only: no frames or
/// landmarks (NF-4).
final class SqliteRoutineRuns implements RoutineRunRepository {
  SqliteRoutineRuns(this._db);

  final Database _db;

  @override
  Future<int> startRun(
    Routine routine,
    DateTime at, {
    String? presetId,
    bool single = false,
  }) async {
    checkPresetId(routine, presetId);
    checkSingle(routine, single: single);
    return _db.transaction((txn) async {
      if (routine.id != 0) {
        final rows = await txn.query(
          'routines',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [routine.id],
        );
        if (rows.isEmpty) {
          throw ArgumentError.value(routine.id, 'routine.id', 'not stored');
        }
      }
      final id = await txn.insert('routine_runs', {
        'routine_id': routine.id == 0 ? null : routine.id,
        'preset_id': presetId,
        'routine_name': routine.name,
        'started_at_us': at.microsecondsSinceEpoch,
        'single': single ? 1 : 0,
      });
      final batch = txn.batch();
      for (final (i, step) in routine.steps.indexed) {
        batch.insert('run_steps', {
          'run_id': id,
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
  Future<void> recordStep(int runId, int step, StepOutcome outcome) =>
      _db.transaction((txn) async {
        await _openRun(txn, runId);
        final steps = await _nextStep(txn, runId, step);
        if (outcome.entryId case final entryId?) {
          await _checkEntry(txn, steps[step], entryId, 'outcome.entryId');
        }
        await txn.update(
          'run_steps',
          {'outcome': outcome.result.name, 'entry_id': outcome.entryId},
          where: 'run_id = ? AND position = ?',
          whereArgs: [runId, step],
        );
      });

  @override
  Future<void> linkEntry(int runId, int step, int entryId) =>
      _db.transaction((txn) async {
        await _openRun(txn, runId);
        final steps = await _nextStep(txn, runId, step);
        await _checkEntry(txn, steps[step], entryId, 'entryId');
        // No outcome yet: the schema's CHECK allows an entry without one
        // (NULL passes it), and closeUnfinished sets only the outcome.
        await txn.update(
          'run_steps',
          {'entry_id': entryId},
          where: 'run_id = ? AND position = ?',
          whereArgs: [runId, step],
        );
      });

  /// Run [runId]'s steps, after checking that [step] is the next to record.
  static Future<List<Map<String, Object?>>> _nextStep(
    Transaction txn,
    int runId,
    int step,
  ) async {
    final steps = await txn.query(
      'run_steps',
      columns: ['exercise_id', 'outcome', 'entry_id'],
      where: 'run_id = ?',
      whereArgs: [runId],
      orderBy: 'position',
    );
    checkNextStep([for (final s in steps) _outcome(s)], step);
    return steps;
  }

  /// Throws unless [entryId] is a stored entry of [step]'s exercise.
  static Future<void> _checkEntry(
    Transaction txn,
    Map<String, Object?> step,
    int entryId,
    String name,
  ) async {
    final exerciseId = step['exercise_id'];
    final entries = await txn.query(
      'exercise_entries',
      columns: ['exercise_id'],
      where: 'id = ?',
      whereArgs: [entryId],
    );
    if (entries.firstOrNull?['exercise_id'] != exerciseId) {
      throw ArgumentError.value(
        entryId,
        name,
        'not a stored entry of $exerciseId',
      );
    }
  }

  @override
  Future<void> finishRun(int runId, DateTime at) =>
      _db.transaction((txn) async {
        final started = await _openRun(txn, runId);
        final missing = await txn.query(
          'run_steps',
          columns: ['position'],
          where: 'run_id = ? AND outcome IS NULL',
          whereArgs: [runId],
          limit: 1,
        );
        if (missing.isNotEmpty) {
          throw ArgumentError.value(runId, 'runId', 'a step has no outcome');
        }
        await txn.update(
          'routine_runs',
          {'finished_at_us': _checkEnd(started, at)},
          where: 'id = ?',
          whereArgs: [runId],
        );
      });

  @override
  Future<void> endEarly(int runId, DateTime at) => _db.transaction((txn) async {
    final started = await _openRun(txn, runId);
    await txn.update(
      'routine_runs',
      {'finished_at_us': _checkEnd(started, at), 'ended_early': 1},
      where: 'id = ?',
      whereArgs: [runId],
    );
    await txn.update(
      'run_steps',
      // A linked step not recorded first loses its link, as in memory.
      {'outcome': StepResult.notReached.name, 'entry_id': null},
      where: 'run_id = ? AND outcome IS NULL',
      whereArgs: [runId],
    );
  });

  @override
  Future<int> closeUnfinished() => _db.transaction((txn) async {
    const open =
        'SELECT id FROM routine_runs '
        'WHERE finished_at_us IS NULL AND ended_early = 0';
    // The current step: the first without an outcome.
    await txn.rawUpdate(
      'UPDATE run_steps SET outcome = ? '
      'WHERE run_id IN ($open) AND outcome IS NULL AND position = ('
      'SELECT MIN(s.position) FROM run_steps s '
      'WHERE s.run_id = run_steps.run_id AND s.outcome IS NULL)',
      [StepResult.partlyDone.name],
    );
    await txn.rawUpdate(
      'UPDATE run_steps SET outcome = ? '
      'WHERE run_id IN ($open) AND outcome IS NULL',
      [StepResult.notReached.name],
    );
    return txn.rawUpdate(
      'UPDATE routine_runs SET ended_early = 1 '
      'WHERE finished_at_us IS NULL AND ended_early = 0',
    );
  });

  @override
  Future<List<StoredRun>> runs() => _db.transaction((txn) async {
    final runs = await txn.query(
      'routine_runs',
      orderBy: 'started_at_us DESC, id DESC',
    );
    if (runs.isEmpty) return const [];
    final steps = await txn.query('run_steps', orderBy: 'run_id, position');
    final entries = {
      for (final e in await SqliteExerciseHistory.readWhereIdIn(
        txn,
        'SELECT entry_id FROM run_steps WHERE entry_id IS NOT NULL',
        const [],
      ))
        e.id: e,
    };
    final stepsByRun = <int, List<StoredRunStep>>{};
    for (final s in steps) {
      final outcome = _outcome(s);
      (stepsByRun[s['run_id']! as int] ??= []).add(
        StoredRunStep(
          step: RoutineStep(
            exerciseId: s['exercise_id']! as String,
            dose: readDose(s),
          ),
          outcome: outcome,
          entry: entries[outcome?.entryId],
        ),
      );
    }
    return [
      for (final r in runs)
        StoredRun(
          id: r['id']! as int,
          routineId: r['routine_id'] as int?,
          presetId: r['preset_id'] as String?,
          routineName: r['routine_name']! as String,
          startedAt: DateTime.fromMicrosecondsSinceEpoch(
            r['started_at_us']! as int,
          ),
          finishedAt: switch (r['finished_at_us']) {
            final int us => DateTime.fromMicrosecondsSinceEpoch(us),
            _ => null,
          },
          status: runStatus(
            finished: r['finished_at_us'] != null,
            endedEarly: r['ended_early'] == 1,
          ),
          single: r['single'] == 1,
          steps: stepsByRun[r['id']! as int] ?? const [],
        ),
    ];
  });

  /// The start time (µs) of run [runId]. Throws [ArgumentError] if it does
  /// not exist or is over.
  static Future<int> _openRun(Transaction txn, int runId) async {
    final rows = await txn.query(
      'routine_runs',
      where: 'id = ?',
      whereArgs: [runId],
    );
    if (rows.isEmpty) throw ArgumentError.value(runId, 'runId', 'unknown');
    final run = rows.single;
    if (run['finished_at_us'] != null || run['ended_early'] == 1) {
      throw ArgumentError.value(runId, 'runId', 'already over');
    }
    return run['started_at_us']! as int;
  }

  static int _checkEnd(int startedAtUs, DateTime at) {
    final us = at.microsecondsSinceEpoch;
    if (us < startedAtUs) {
      throw ArgumentError.value(at, 'at', 'before the run started');
    }
    return us;
  }

  static StepOutcome? _outcome(Map<String, Object?> row) =>
      switch (row['outcome']) {
        final String name => StepOutcome(
          StepResult.values.byName(name),
          entryId: row['entry_id'] as int?,
        ),
        _ => null,
      };
}
