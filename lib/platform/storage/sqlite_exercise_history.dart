import 'package:coach_core/coach_core.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/history/exercise_history_repository.dart';

/// [ExerciseHistoryRepository] on the exercise tables of
/// `SqliteUserDataStore` (D40, D43(e); added in schema 7), in the same
/// database, so delete-all clears it with everything else (HE-3).
///
/// Holds numbers per set and per rep only: no frames or landmarks (NF-4).
final class SqliteExerciseHistory implements ExerciseHistoryRepository {
  SqliteExerciseHistory(this._db);

  final Database _db;

  @override
  Future<int> startEntry(CompletedSet firstSet) async {
    if (firstSet.exerciseId.isEmpty) {
      throw ArgumentError.value(firstSet.exerciseId, 'exerciseId', 'empty');
    }
    return _db.transaction((txn) async {
      final id = await txn.insert('exercise_entries', {
        'exercise_id': firstSet.exerciseId,
        'exercise_name': firstSet.exerciseName,
        'started_at_us': firstSet.startedAt.microsecondsSinceEpoch,
      });
      await _insertSet(txn, id, 1, firstSet);
      return id;
    });
  }

  @override
  Future<void> addSet(int entryId, CompletedSet set) =>
      _db.transaction((txn) async {
        final entry = await _entryRow(txn, entryId);
        if (entry['finished_at_us'] != null) {
          throw ArgumentError.value(entryId, 'entryId', 'already finished');
        }
        // R6: a set coached on both sides has a row per side.
        final count =
            (await txn.rawQuery(
                  'SELECT COUNT(DISTINCT position) AS n FROM entry_sets '
                  'WHERE entry_id = ?',
                  [entryId],
                )).single['n']!
                as int;
        if (count >= DoseLimits.maxSets) {
          throw ArgumentError.value(entryId, 'entryId', 'has its maximum sets');
        }
        if (set.exerciseId != entry['exercise_id']) {
          throw ArgumentError.value(set.exerciseId, 'set', 'another exercise');
        }
        await _insertSet(txn, entryId, count + 1, set);
      });

  static Future<void> _insertSet(
    Transaction txn,
    int entryId,
    int position,
    CompletedSet set,
  ) async {
    final setId = await txn.insert('entry_sets', {
      'entry_id': entryId,
      'position': position,
      'exercise_name': set.exerciseName,
      'started_at_us': set.startedAt.microsecondsSinceEpoch,
      'finished_at_us': set.finishedAt.microsecondsSinceEpoch,
      'is_hold': set.isHold ? 1 : 0,
      'held_us': set.held.inMicroseconds,
      'coached_side': set.coachedSide?.name,
    });
    final batch = txn.batch();
    if (set.selfReported case final other?) {
      batch.insert('entry_other_sides', {
        'set_id': setId,
        'side': other.side.name,
        'done': other.done ? 1 : 0,
      });
    }
    for (final rep in set.reps) {
      batch.insert('entry_reps', {
        'set_id': setId,
        'number': rep.number,
        'completed_at_us': rep.completedAt.inMicroseconds,
      });
      for (final (i, ruleId) in rep.flaggedRules.indexed) {
        batch.insert('entry_form_events', {
          'set_id': setId,
          'rep_number': rep.number,
          'position': i,
          'rule_id': ruleId,
        });
      }
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> addOtherSide(int entryId, SelfReportedSide other) =>
      _db.transaction((txn) async {
        await _entryRow(txn, entryId);
        final rows = await txn.query(
          'entry_sets',
          columns: ['id', 'coached_side'],
          where:
              'entry_id = ? AND position = '
              '(SELECT MAX(position) FROM entry_sets WHERE entry_id = ?)',
          whereArgs: [entryId, entryId],
        );
        final last = rows.first;
        final coached = last['coached_side'];
        // R6: a set with a second coached side has no self-paced side.
        if (rows.length > 1 ||
            coached is! String ||
            coached == other.side.name) {
          throw ArgumentError.value(
            other,
            'other',
            'the last set has no coached side, or it is this one',
          );
        }
        try {
          await txn.insert('entry_other_sides', {
            'set_id': last['id'],
            'side': other.side.name,
            'done': other.done ? 1 : 0,
          }, conflictAlgorithm: ConflictAlgorithm.abort);
        } on DatabaseException catch (e) {
          if (e.isUniqueConstraintError()) {
            throw ArgumentError.value(other, 'other', 'already reported');
          }
          rethrow;
        }
      });

  @override
  Future<void> addSecondSide(int entryId, CompletedSet second) =>
      _db.transaction((txn) async {
        final entry = await _entryRow(txn, entryId);
        if (entry['finished_at_us'] != null) {
          throw ArgumentError.value(entryId, 'entryId', 'already finished');
        }
        final rows = await txn.query(
          'entry_sets',
          columns: ['id', 'position', 'coached_side', 'is_hold'],
          where:
              'entry_id = ? AND position = '
              '(SELECT MAX(position) FROM entry_sets WHERE entry_id = ?)',
          whereArgs: [entryId, entryId],
        );
        final coached = rows.first['coached_side'];
        final hasOther = (await txn.query(
          'entry_other_sides',
          where: 'set_id = ?',
          whereArgs: [rows.first['id']],
        )).isNotEmpty;
        if (rows.length > 1 ||
            hasOther ||
            coached is! String ||
            second.coachedSide?.name == coached ||
            second.coachedSide == null ||
            second.secondSide != null ||
            second.selfReported != null ||
            (second.isHold ? 1 : 0) != rows.first['is_hold'] ||
            second.exerciseId != entry['exercise_id']) {
          throw ArgumentError.value(
            second,
            'second',
            'not the other coached side of the last set, or already stored',
          );
        }
        await _insertSet(txn, entryId, rows.first['position']! as int, second);
      });

  @override
  Future<void> finishEntry(int entryId, DateTime at) =>
      _db.transaction((txn) async {
        final entry = await _entryRow(txn, entryId);
        if (entry['finished_at_us'] != null) {
          throw ArgumentError.value(entryId, 'entryId', 'already finished');
        }
        if (at.microsecondsSinceEpoch < (entry['started_at_us']! as int)) {
          throw ArgumentError.value(at, 'at', 'before the entry started');
        }
        await txn.update(
          'exercise_entries',
          {'finished_at_us': at.microsecondsSinceEpoch},
          where: 'id = ?',
          whereArgs: [entryId],
        );
      });

  @override
  Future<void> rateEntry(int entryId, FeelRating rating) async {
    final changed = await _db.update(
      'exercise_entries',
      {'feel_rating': rating.name},
      where: 'id = ?',
      whereArgs: [entryId],
    );
    if (changed == 0) {
      throw ArgumentError.value(entryId, 'entryId', 'unknown');
    }
  }

  static Future<Map<String, Object?>> _entryRow(
    Transaction txn,
    int entryId,
  ) async {
    final rows = await txn.query(
      'exercise_entries',
      where: 'id = ?',
      whereArgs: [entryId],
    );
    if (rows.isEmpty) throw ArgumentError.value(entryId, 'entryId', 'unknown');
    return rows.single;
  }

  @override
  Future<List<ExerciseEntry>> entries() => _db.transaction(
    (txn) async => _read(
      txn,
      await txn.query(
        'exercise_entries',
        orderBy: 'started_at_us DESC, id DESC',
      ),
      'SELECT id FROM exercise_entries',
      const [],
    ),
  );

  @override
  Future<ExerciseEntry?> latestFinishedEntry(String exerciseId) =>
      _db.transaction((txn) async {
        final rows = await txn.query(
          'exercise_entries',
          where: 'exercise_id = ? AND finished_at_us IS NOT NULL',
          whereArgs: [exerciseId],
          orderBy: 'finished_at_us DESC, id DESC',
          limit: 1,
        );
        if (rows.isEmpty) return null;
        return (await _read(txn, rows, 'SELECT ?', [rows.single['id']])).single;
      });

  /// The entries whose ids [idQuery] (with [args]) selects, with their
  /// sets, in no set order. Used by the routine run store to read the
  /// entries its steps made.
  static Future<List<ExerciseEntry>> readWhereIdIn(
    DatabaseExecutor txn,
    String idQuery,
    List<Object?> args,
  ) async => _read(
    txn,
    await txn.query(
      'exercise_entries',
      where: 'id IN ($idQuery)',
      whereArgs: args,
    ),
    idQuery,
    args,
  );

  /// The entries of [rows], in their order, with their sets. [idQuery]
  /// (with [args]) selects the ids of [rows]: a subquery rather than one
  /// bound variable per entry, since older Android SQLite allows only 999.
  static Future<List<ExerciseEntry>> _read(
    DatabaseExecutor txn,
    List<Map<String, Object?>> rows,
    String idQuery,
    List<Object?> args,
  ) async {
    if (rows.isEmpty) return const [];
    final sets = await txn.query(
      'entry_sets',
      where: 'entry_id IN ($idQuery)',
      whereArgs: args,
      // A set's first coached side was stored first (R6).
      orderBy: 'entry_id, position, id',
    );
    final reps = await txn.rawQuery(
      'SELECT r.* FROM entry_reps r '
      'JOIN entry_sets s ON s.id = r.set_id '
      'WHERE s.entry_id IN ($idQuery) '
      'ORDER BY r.set_id, r.number',
      args,
    );
    final events = await txn.rawQuery(
      'SELECT f.* FROM entry_form_events f '
      'JOIN entry_sets s ON s.id = f.set_id '
      'WHERE s.entry_id IN ($idQuery) '
      'ORDER BY f.set_id, f.rep_number, f.position',
      args,
    );
    final others = await txn.rawQuery(
      'SELECT o.* FROM entry_other_sides o '
      'JOIN entry_sets s ON s.id = o.set_id '
      'WHERE s.entry_id IN ($idQuery)',
      args,
    );

    final otherBySet = {
      for (final o in others)
        o['set_id']! as int: SelfReportedSide(
          side: Side.fromName(o['side']! as String),
          done: o['done'] == 1,
        ),
    };
    final rulesByRep = <(int, int), List<String>>{};
    for (final f in events) {
      (rulesByRep[(f['set_id']! as int, f['rep_number']! as int)] ??= []).add(
        f['rule_id']! as String,
      );
    }
    final repsBySet = <int, List<RepResult>>{};
    for (final r in reps) {
      final setId = r['set_id']! as int;
      final number = r['number']! as int;
      (repsBySet[setId] ??= []).add(
        RepResult(
          number: number,
          completedAt: Duration(microseconds: r['completed_at_us']! as int),
          flaggedRules: rulesByRep[(setId, number)] ?? const [],
        ),
      );
    }
    final exerciseOf = {
      for (final e in rows) e['id']! as int: e['exercise_id']! as String,
    };
    final setsByEntry = <int, List<CompletedSet>>{};
    int? lastEntry, lastPosition;
    for (final s in sets) {
      final id = s['id']! as int;
      final entryId = s['entry_id']! as int;
      final position = s['position']! as int;
      final set = CompletedSet(
        exerciseId: exerciseOf[entryId]!,
        exerciseName: s['exercise_name']! as String,
        startedAt: _time(s['started_at_us']),
        finishedAt: _time(s['finished_at_us']),
        isHold: s['is_hold'] == 1,
        held: Duration(microseconds: s['held_us']! as int),
        reps: repsBySet[id] ?? const [],
        coachedSide: switch (s['coached_side']) {
          final String name => Side.fromName(name),
          _ => null,
        },
        selfReported: otherBySet[id],
      );
      final entrySets = setsByEntry[entryId] ??= [];
      // R6: a second row at the same position is the set's second side.
      if (entryId == lastEntry && position == lastPosition) {
        entrySets.last = entrySets.last.withSecondSide(set);
      } else {
        entrySets.add(set);
      }
      lastEntry = entryId;
      lastPosition = position;
    }
    return [
      for (final e in rows)
        ExerciseEntry(
          id: e['id']! as int,
          exerciseId: e['exercise_id']! as String,
          exerciseName: e['exercise_name']! as String,
          startedAt: _time(e['started_at_us']),
          finishedAt: switch (e['finished_at_us']) {
            final int us => _time(us),
            _ => null,
          },
          feelRating: switch (e['feel_rating']) {
            final String name => FeelRating.fromName(name),
            _ => null,
          },
          sets: setsByEntry[e['id']! as int] ?? const [],
        ),
    ];
  }

  static DateTime _time(Object? us) =>
      DateTime.fromMicrosecondsSinceEpoch(us! as int);
}
