import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/history/exercise_history_repository.dart';
import '../../features/history/user_data_store.dart';
import 'sqlite_exercise_history.dart';

/// [UserDataStore] in an SQLite database on the device (D24).
///
/// Holds session summaries only: no camera frames or landmarks (NF-4).
/// Programmes and intakes are kept as JSON next to the columns history
/// needs (the rule-table version, RE-5); sessions, sets, reps and form
/// events are tables, one row per rep and per rule that fired (FC-7). The
/// self-reported side of a per-side set has its own table (D29). Each
/// session may hold the user's feel rating, and each programme its set
/// level (D30). Schema 7 drops the posture check tables (D39, D43) and adds
/// the exercise history of the v0.4 flow (D40, D43(e)): entries, their sets
/// with reps, form events and self-reported sides, and a set level per
/// exercise ([exerciseHistory]). The programme and session tables stay
/// until M8 removes the old flow and drops them.
final class SqliteUserDataStore implements UserDataStore {
  SqliteUserDataStore._(this._db)
    : exerciseHistory = SqliteExerciseHistory(_db);

  /// The database file, relative to the platform's database folder.
  static const fileName = 'posture_coach.db';

  /// Schema changes, in order. Entry `i` takes the schema from version `i`
  /// to `i + 1`; the schema version is the length of this list. Never edit
  /// a shipped entry: add a new one.
  static const migrations = <List<String>>[
    // 1: first schema.
    [
      'CREATE TABLE programmes ( '
          'id TEXT PRIMARY KEY, '
          'created_at_us INTEGER NOT NULL, '
          'rule_table_version TEXT NOT NULL, '
          'intake_json TEXT NOT NULL, '
          'programme_json TEXT NOT NULL '
          ')',
      'CREATE TABLE sessions ( '
          'id INTEGER PRIMARY KEY, '
          'programme_id TEXT NOT NULL '
          'REFERENCES programmes (id) ON DELETE CASCADE, '
          'started_at_us INTEGER NOT NULL, '
          'completed INTEGER NOT NULL DEFAULT 0 '
          ')',
      'CREATE TABLE exercise_results ( '
          'id INTEGER PRIMARY KEY, '
          'session_id INTEGER NOT NULL '
          'REFERENCES sessions (id) ON DELETE CASCADE, '
          'exercise_id TEXT NOT NULL, '
          'exercise_name TEXT NOT NULL, '
          'started_at_us INTEGER NOT NULL, '
          'finished_at_us INTEGER NOT NULL, '
          'is_hold INTEGER NOT NULL, '
          'held_us INTEGER NOT NULL '
          ')',
      'CREATE TABLE reps ( '
          'exercise_result_id INTEGER NOT NULL '
          'REFERENCES exercise_results (id) ON DELETE CASCADE, '
          'number INTEGER NOT NULL, '
          'completed_at_us INTEGER NOT NULL, '
          'PRIMARY KEY (exercise_result_id, number) '
          ')',
      // One row per rule that fired during a rep, in rule order.
      'CREATE TABLE form_events ( '
          'exercise_result_id INTEGER NOT NULL, '
          'rep_number INTEGER NOT NULL, '
          'position INTEGER NOT NULL, '
          'rule_id TEXT NOT NULL, '
          'PRIMARY KEY (exercise_result_id, rep_number, position), '
          'FOREIGN KEY (exercise_result_id, rep_number) '
          'REFERENCES reps (exercise_result_id, number) ON DELETE CASCADE '
          ')',
      'CREATE INDEX sessions_by_start ON sessions (started_at_us, id)',
    ],
    // 2: Finish session (D28). Null while the session is open.
    ['ALTER TABLE sessions ADD COLUMN finished_at_us INTEGER'],
    // 3: the uncoached side of a per-side set (D29), self-reported. Its own
    // table, apart from the measured reps and form events, with nothing to
    // hold a rep count, hold time or form event.
    [
      'CREATE TABLE self_reported_sides ( '
          'exercise_result_id INTEGER PRIMARY KEY '
          'REFERENCES exercise_results (id) ON DELETE CASCADE, '
          "side TEXT NOT NULL CHECK (side IN ('left', 'right')), "
          'done INTEGER NOT NULL CHECK (done IN (0, 1)) '
          ')',
    ],
    // 4: the side the camera coached in a per-side set (D29), stored with
    // the set when the coached side ends, before the other side is
    // reported. Sets stored under 3 with an other side get the opposite.
    [
      'ALTER TABLE exercise_results ADD COLUMN coached_side TEXT '
          "CHECK (coached_side IN ('left', 'right'))",
      'UPDATE exercise_results SET coached_side = ( '
          "SELECT CASE o.side WHEN 'left' THEN 'right' ELSE 'left' END "
          'FROM self_reported_sides o WHERE o.exercise_result_id = '
          'exercise_results.id)',
    ],
    // 5: D30. The user's answer to "How did that feel?" per session (null
    // if not answered), and each programme's set level: the sets per
    // exercise and the rated session whose offer was answered. A programme
    // without a row is at 1 set.
    [
      'ALTER TABLE sessions ADD COLUMN feel_rating TEXT '
          "CHECK (feel_rating IN ('tooEasy', 'aboutRight', 'tooHard'))",
      'CREATE TABLE set_levels ( '
          'programme_id TEXT PRIMARY KEY '
          'REFERENCES programmes (id) ON DELETE CASCADE, '
          'sets INTEGER NOT NULL CHECK (sets BETWEEN 1 AND 2), '
          'offer_answered_after INTEGER '
          ')',
    ],
    // 6: posture checks (HE-5, D31): when, the side towards the camera, how
    // many captures were averaged, and one row per measure. Values only:
    // no column can hold an image or landmarks (NF-4).
    [
      'CREATE TABLE posture_checks ( '
          'id INTEGER PRIMARY KEY, '
          'checked_at_us INTEGER NOT NULL, '
          "near_side TEXT NOT NULL CHECK (near_side IN ('left', 'right')), "
          'captures INTEGER NOT NULL CHECK (captures >= 1) '
          ')',
      'CREATE TABLE posture_values ( '
          'check_id INTEGER NOT NULL '
          'REFERENCES posture_checks (id) ON DELETE CASCADE, '
          'measure TEXT NOT NULL '
          "CHECK (measure IN ('headAngle', 'shoulderAheadOfHip')), "
          'value REAL NOT NULL, '
          'PRIMARY KEY (check_id, measure) '
          ')',
    ],
    // 7: M6. The posture check is gone (D39, D43): its tables are dropped
    // with their rows. Exercise history (D40, D43(e)): one entry per
    // exercise run, created with its first set, with 1 to 2 sets (D30);
    // each set's reps, form events (FC-7) and self-reported other side
    // (D29) in their own tables, as in schema 1 and 3; a set level per
    // exercise (D30). Values only: no column can hold an image or
    // landmarks (NF-4). The old programme and session tables stay until M8.
    [
      'DROP TABLE posture_values',
      'DROP TABLE posture_checks',
      'CREATE TABLE exercise_entries ( '
          'id INTEGER PRIMARY KEY, '
          "exercise_id TEXT NOT NULL CHECK (exercise_id <> ''), "
          'exercise_name TEXT NOT NULL, '
          'started_at_us INTEGER NOT NULL, '
          'finished_at_us INTEGER '
          'CHECK (finished_at_us IS NULL OR finished_at_us >= started_at_us), '
          'feel_rating TEXT '
          "CHECK (feel_rating IN ('tooEasy', 'aboutRight', 'tooHard')) "
          ')',
      'CREATE INDEX entries_by_start ON exercise_entries (started_at_us, id)',
      'CREATE INDEX entries_by_exercise ON exercise_entries '
          '(exercise_id, finished_at_us, id)',
      'CREATE TABLE entry_sets ( '
          'id INTEGER PRIMARY KEY, '
          'entry_id INTEGER NOT NULL '
          'REFERENCES exercise_entries (id) ON DELETE CASCADE, '
          'position INTEGER NOT NULL CHECK (position BETWEEN 1 AND 2), '
          'exercise_name TEXT NOT NULL, '
          'started_at_us INTEGER NOT NULL, '
          'finished_at_us INTEGER NOT NULL, '
          'is_hold INTEGER NOT NULL CHECK (is_hold IN (0, 1)), '
          'held_us INTEGER NOT NULL, '
          'coached_side TEXT '
          "CHECK (coached_side IN ('left', 'right')), "
          'UNIQUE (entry_id, position) '
          ')',
      'CREATE TABLE entry_reps ( '
          'set_id INTEGER NOT NULL '
          'REFERENCES entry_sets (id) ON DELETE CASCADE, '
          'number INTEGER NOT NULL, '
          'completed_at_us INTEGER NOT NULL, '
          'PRIMARY KEY (set_id, number) '
          ')',
      // One row per rule that fired during a rep, in rule order.
      'CREATE TABLE entry_form_events ( '
          'set_id INTEGER NOT NULL, '
          'rep_number INTEGER NOT NULL, '
          'position INTEGER NOT NULL, '
          'rule_id TEXT NOT NULL, '
          'PRIMARY KEY (set_id, rep_number, position), '
          'FOREIGN KEY (set_id, rep_number) '
          'REFERENCES entry_reps (set_id, number) ON DELETE CASCADE '
          ')',
      'CREATE TABLE entry_other_sides ( '
          'set_id INTEGER PRIMARY KEY '
          'REFERENCES entry_sets (id) ON DELETE CASCADE, '
          "side TEXT NOT NULL CHECK (side IN ('left', 'right')), "
          'done INTEGER NOT NULL CHECK (done IN (0, 1)) '
          ')',
      // An exercise without a row is at 1 set. No foreign key on the
      // answered entry: removing an entry must never reset the level
      // (saveSetLevel checks the id when it is stored).
      'CREATE TABLE exercise_set_levels ( '
          'exercise_id TEXT PRIMARY KEY, '
          'sets INTEGER NOT NULL CHECK (sets BETWEEN 1 AND 2), '
          'offer_answered_after INTEGER '
          ')',
    ],
  ];

  static int get schemaVersion => migrations.length;

  /// Every table, children first.
  static const tables = [
    'exercise_set_levels',
    'entry_other_sides',
    'entry_form_events',
    'entry_reps',
    'entry_sets',
    'exercise_entries',
    'set_levels',
    'self_reported_sides',
    'form_events',
    'reps',
    'exercise_results',
    'sessions',
    'programmes',
  ];

  /// Opens (creating or migrating) the database at [path]. Tests pass an
  /// FFI [factory] and a temporary or in-memory path.
  static Future<SqliteUserDataStore> open({
    DatabaseFactory? factory,
    String path = fileName,
  }) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => _migrate(db, 0, version),
        onUpgrade: _migrate,
        onDowngrade: (_, from, to) => throw StateError(
          'Database schema $from is newer than this app ($to)',
        ),
      ),
    );
    return SqliteUserDataStore._(db);
  }

  /// Deletes the database file at [path] without opening it: delete-all
  /// when the file exists but could not be opened (HE-3).
  static Future<void> deleteFile({
    DatabaseFactory? factory,
    String path = fileName,
  }) => (factory ?? databaseFactory).deleteDatabase(path);

  static Future<void> _migrate(Database db, int from, int to) async {
    for (var v = from; v < to; v++) {
      for (final sql in migrations[v]) {
        await db.execute(sql);
      }
    }
  }

  final Database _db;

  @override
  final ExerciseHistoryRepository exerciseHistory;

  Future<void> close() => _db.close();

  @override
  Future<void> saveProgramme(SavedProgramme programme) async {
    try {
      await _db.insert('programmes', {
        'id': programme.id,
        'created_at_us': programme.createdAt.microsecondsSinceEpoch,
        'rule_table_version': programme.ruleTableVersion,
        'intake_json': jsonEncode(programme.intake.toJson()),
        'programme_json': jsonEncode(programme.programme.toJson()),
      }, conflictAlgorithm: ConflictAlgorithm.abort);
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw ArgumentError.value(programme.id, 'id', 'already stored');
      }
      rethrow;
    }
  }

  @override
  Future<SavedProgramme?> latestProgramme() async {
    final rows = await _db.query(
      'programmes',
      orderBy: 'created_at_us DESC, rowid DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : _programmeFrom(rows.single);
  }

  @override
  Future<SavedProgramme?> programme(String id) async {
    final rows = await _db.query(
      'programmes',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : _programmeFrom(rows.single);
  }

  static SavedProgramme _programmeFrom(Map<String, Object?> row) {
    final programme = Programme.fromJson(
      jsonDecode(row['programme_json']! as String) as Map<String, Object?>,
    );
    if (programme.ruleTableVersion != row['rule_table_version']) {
      throw FormatException(
        'Programme ${row['id']}: rule-table version column and JSON differ',
      );
    }
    return SavedProgramme(
      id: row['id']! as String,
      createdAt: DateTime.fromMicrosecondsSinceEpoch(
        row['created_at_us']! as int,
      ),
      intake: IntakeResponse.fromJson(
        jsonDecode(row['intake_json']! as String) as Map<String, Object?>,
      ),
      programme: programme,
    );
  }

  @override
  Future<SetLevel> setLevel(String programmeId) async {
    final rows = await _db.query(
      'set_levels',
      where: 'programme_id = ?',
      whereArgs: [programmeId],
    );
    if (rows.isEmpty) return SetLevel();
    return SetLevel(
      sets: rows.single['sets']! as int,
      offerAnsweredAfter: rows.single['offer_answered_after'] as int?,
    );
  }

  @override
  Future<void> saveSetLevel(String programmeId, SetLevel level) async {
    try {
      await _db.insert('set_levels', {
        'programme_id': programmeId,
        'sets': level.sets,
        'offer_answered_after': level.offerAnsweredAfter,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } on DatabaseException catch (e) {
      if (_isForeignKeyError(e)) {
        throw ArgumentError.value(programmeId, 'programmeId', 'not stored');
      }
      rethrow;
    }
  }

  @override
  Future<int> startSession({
    required String programmeId,
    required DateTime startedAt,
  }) async {
    try {
      return await _db.insert('sessions', {
        'programme_id': programmeId,
        'started_at_us': startedAt.microsecondsSinceEpoch,
      });
    } on DatabaseException catch (e) {
      if (_isForeignKeyError(e)) {
        throw ArgumentError.value(programmeId, 'programmeId', 'not stored');
      }
      rethrow;
    }
  }

  @override
  Future<void> addSet(int sessionId, CompletedSet set) async {
    try {
      await _db.transaction((txn) async {
        final resultId = await txn.insert('exercise_results', {
          'session_id': sessionId,
          'exercise_id': set.exerciseId,
          'exercise_name': set.exerciseName,
          'started_at_us': set.startedAt.microsecondsSinceEpoch,
          'finished_at_us': set.finishedAt.microsecondsSinceEpoch,
          'is_hold': set.isHold ? 1 : 0,
          'held_us': set.held.inMicroseconds,
          'coached_side': set.coachedSide?.name,
        });
        final batch = txn.batch();
        if (set.selfReported case final other?) {
          batch.insert('self_reported_sides', {
            'exercise_result_id': resultId,
            'side': other.side.name,
            'done': other.done ? 1 : 0,
          });
        }
        for (final rep in set.reps) {
          batch.insert('reps', {
            'exercise_result_id': resultId,
            'number': rep.number,
            'completed_at_us': rep.completedAt.inMicroseconds,
          });
          for (final (i, ruleId) in rep.flaggedRules.indexed) {
            batch.insert('form_events', {
              'exercise_result_id': resultId,
              'rep_number': rep.number,
              'position': i,
              'rule_id': ruleId,
            });
          }
        }
        await batch.commit(noResult: true);
      });
    } on DatabaseException catch (e) {
      if (_isForeignKeyError(e)) {
        throw ArgumentError.value(sessionId, 'sessionId', 'unknown');
      }
      rethrow;
    }
  }

  @override
  Future<void> addOtherSide(int sessionId, SelfReportedSide other) =>
      _db.transaction((txn) async {
        final last = await txn.query(
          'exercise_results',
          columns: ['id', 'coached_side'],
          where: 'session_id = ?',
          whereArgs: [sessionId],
          orderBy: 'id DESC',
          limit: 1,
        );
        if (last.isEmpty) {
          throw ArgumentError.value(sessionId, 'sessionId', 'no set to add to');
        }
        final coached = last.single['coached_side'];
        if (coached is! String || coached == other.side.name) {
          throw ArgumentError.value(
            other,
            'other',
            'the last set has no coached side, or it is this one',
          );
        }
        try {
          await txn.insert('self_reported_sides', {
            'exercise_result_id': last.single['id'],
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
  Future<void> markCompleted(int sessionId) async {
    final changed = await _db.update(
      'sessions',
      {'completed': 1},
      where: 'id = ?',
      whereArgs: [sessionId],
    );
    if (changed == 0) {
      throw ArgumentError.value(sessionId, 'sessionId', 'unknown');
    }
  }

  @override
  Future<void> finishSession(int sessionId, DateTime at) async {
    final changed = await _db.update(
      'sessions',
      {'finished_at_us': at.microsecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [sessionId],
    );
    if (changed == 0) {
      throw ArgumentError.value(sessionId, 'sessionId', 'unknown');
    }
  }

  @override
  Future<void> rateSession(int sessionId, FeelRating rating) async {
    final changed = await _db.update(
      'sessions',
      {'feel_rating': rating.name},
      where: 'id = ?',
      whereArgs: [sessionId],
    );
    if (changed == 0) {
      throw ArgumentError.value(sessionId, 'sessionId', 'unknown');
    }
  }

  @override
  Future<List<SessionRecord>> sessions() => _sessions();

  @override
  Future<SessionRecord?> latestSession() async =>
      (await _sessions(limit: 1)).firstOrNull;

  Future<List<SessionRecord>> _sessions({int? limit}) =>
      _db.transaction((txn) async {
        final sessions = await txn.query(
          'sessions',
          orderBy: 'started_at_us DESC, id DESC',
          limit: limit,
        );
        if (sessions.isEmpty) return const [];
        final ids = [for (final s in sessions) s['id']! as int];
        final marks = List.filled(ids.length, '?').join(', ');
        final results = await txn.query(
          'exercise_results',
          where: 'session_id IN ($marks)',
          whereArgs: ids,
          orderBy: 'id',
        );
        final reps = await txn.rawQuery(
          'SELECT r.* FROM reps r '
          'JOIN exercise_results e ON e.id = r.exercise_result_id '
          'WHERE e.session_id IN ($marks) '
          'ORDER BY r.exercise_result_id, r.number',
          ids,
        );
        final events = await txn.rawQuery(
          'SELECT f.* FROM form_events f '
          'JOIN exercise_results e ON e.id = f.exercise_result_id '
          'WHERE e.session_id IN ($marks) '
          'ORDER BY f.exercise_result_id, f.rep_number, f.position',
          ids,
        );

        final otherSides = await txn.rawQuery(
          'SELECT o.* FROM self_reported_sides o '
          'JOIN exercise_results e ON e.id = o.exercise_result_id '
          'WHERE e.session_id IN ($marks)',
          ids,
        );
        final otherSideByResult = {
          for (final o in otherSides)
            o['exercise_result_id']! as int: SelfReportedSide(
              side: Side.fromName(o['side']! as String),
              done: o['done'] == 1,
            ),
        };

        final rulesByRep = <(int, int), List<String>>{};
        for (final f in events) {
          (rulesByRep[(
                    f['exercise_result_id']! as int,
                    f['rep_number']! as int,
                  )] ??=
                  [])
              .add(f['rule_id']! as String);
        }
        final repsByResult = <int, List<RepResult>>{};
        for (final r in reps) {
          final resultId = r['exercise_result_id']! as int;
          final number = r['number']! as int;
          (repsByResult[resultId] ??= []).add(
            RepResult(
              number: number,
              completedAt: Duration(microseconds: r['completed_at_us']! as int),
              flaggedRules: rulesByRep[(resultId, number)] ?? const [],
            ),
          );
        }
        final setsBySession = <int, List<CompletedSet>>{};
        for (final e in results) {
          final id = e['id']! as int;
          (setsBySession[e['session_id']! as int] ??= []).add(
            CompletedSet(
              exerciseId: e['exercise_id']! as String,
              exerciseName: e['exercise_name']! as String,
              startedAt: _time(e['started_at_us']),
              finishedAt: _time(e['finished_at_us']),
              isHold: e['is_hold'] == 1,
              held: Duration(microseconds: e['held_us']! as int),
              reps: repsByResult[id] ?? const [],
              coachedSide: switch (e['coached_side']) {
                final String name => Side.fromName(name),
                _ => null,
              },
              selfReported: otherSideByResult[id],
            ),
          );
        }
        return [
          for (final s in sessions)
            SessionRecord(
              id: s['id']! as int,
              programmeId: s['programme_id']! as String,
              startedAt: _time(s['started_at_us']),
              completed: s['completed'] == 1,
              finishedAt: switch (s['finished_at_us']) {
                final int us => _time(us),
                _ => null,
              },
              feelRating: switch (s['feel_rating']) {
                final String name => FeelRating.fromName(name),
                _ => null,
              },
              sets: setsBySession[s['id']! as int] ?? const [],
            ),
        ];
      });

  @override
  Future<void> deleteAll() async {
    await _db.transaction((txn) async {
      for (final table in tables) {
        await txn.delete(table);
      }
    });
    // Rewrites the file so deleted rows do not linger in free pages.
    await _db.execute('VACUUM');
  }

  static DateTime _time(Object? us) =>
      DateTime.fromMicrosecondsSinceEpoch(us! as int);

  // Tied to SQLite's message text; sqflite has no error code for it.
  static bool _isForeignKeyError(DatabaseException e) =>
      e.toString().contains('FOREIGN KEY constraint failed');
}
