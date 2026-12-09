import 'package:sqflite/sqflite.dart';

import '../../features/history/exercise_history_repository.dart';
import '../../features/history/routine_repository.dart';
import '../../features/history/routine_run_repository.dart';
import '../../features/history/user_data_store.dart';
import 'sqlite_exercise_history.dart';
import 'sqlite_routine_runs.dart';
import 'sqlite_routines.dart';

/// [UserDataStore] in an SQLite database on the device (D24).
///
/// Holds exercise summaries only: no camera frames or landmarks (NF-4):
/// the exercise history (D40, D43(e)): entries, their sets with reps,
/// form events and self-reported sides (D29) ([exerciseHistory]); and
/// since schema 9 the user's routines ([routines]) and routine runs
/// ([routineRuns], D51). Schema 7 dropped the posture check tables (D39,
/// D43); schema 8 drops the programme and session tables of the old flow
/// (D43(f), M8); schema 9 lifts an entry's set cap to
/// `DoseLimits.maxSets` (D52); schema 10 drops the set levels of D30's
/// set offer (D52, R3).
final class SqliteUserDataStore implements UserDataStore {
  SqliteUserDataStore._(this._db)
    : exerciseHistory = SqliteExerciseHistory(_db),
      routines = SqliteRoutines(_db),
      routineRuns = SqliteRoutineRuns(_db);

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
    // 8: M8. The old flow is gone (D40, D43(d)): its programme and session
    // tables are dropped, children first, with their rows. Start fresh, no
    // migration (D43(f)); the exercise history of schema 7 is kept.
    [
      'DROP TABLE set_levels',
      'DROP TABLE self_reported_sides',
      'DROP TABLE form_events',
      'DROP TABLE reps',
      'DROP TABLE exercise_results',
      'DROP TABLE sessions',
      'DROP TABLE programmes',
    ],
    // 9: R2 (D51, D52). An entry takes up to 5 sets (DoseLimits.maxSets):
    // entry_sets is rebuilt with the new CHECK, children with it, rows
    // kept. Children are dropped before their parents so no row cascades
    // away; renaming each new table updates the references to it.
    //
    // The user's routines with their steps, and routine runs with each
    // step's dose, outcome (StepResult) and entry. A run keeps the name it
    // was started under; deleting a routine keeps its runs (SET NULL).
    // A run with no finish time and no ended-early flag is in progress;
    // the flag without a finish time marks one closed as unfinished on
    // the next start (D51). Steps are numbered from 0, as in Routine.
    // Dose columns repeat the D52 limits of DoseLimits as of schema 9.
    // Values only: no column can hold an image or landmarks (NF-4).
    [
      'CREATE TABLE entry_sets_v9 ( '
          'id INTEGER PRIMARY KEY, '
          'entry_id INTEGER NOT NULL '
          'REFERENCES exercise_entries (id) ON DELETE CASCADE, '
          'position INTEGER NOT NULL CHECK (position BETWEEN 1 AND 5), '
          'exercise_name TEXT NOT NULL, '
          'started_at_us INTEGER NOT NULL, '
          'finished_at_us INTEGER NOT NULL, '
          'is_hold INTEGER NOT NULL CHECK (is_hold IN (0, 1)), '
          'held_us INTEGER NOT NULL, '
          'coached_side TEXT '
          "CHECK (coached_side IN ('left', 'right')), "
          'UNIQUE (entry_id, position) '
          ')',
      'INSERT INTO entry_sets_v9 (id, entry_id, position, exercise_name, '
          'started_at_us, finished_at_us, is_hold, held_us, coached_side) '
          'SELECT id, entry_id, position, exercise_name, started_at_us, '
          'finished_at_us, is_hold, held_us, coached_side FROM entry_sets',
      'CREATE TABLE entry_reps_v9 ( '
          'set_id INTEGER NOT NULL '
          'REFERENCES entry_sets_v9 (id) ON DELETE CASCADE, '
          'number INTEGER NOT NULL, '
          'completed_at_us INTEGER NOT NULL, '
          'PRIMARY KEY (set_id, number) '
          ')',
      'INSERT INTO entry_reps_v9 (set_id, number, completed_at_us) '
          'SELECT set_id, number, completed_at_us FROM entry_reps',
      'CREATE TABLE entry_form_events_v9 ( '
          'set_id INTEGER NOT NULL, '
          'rep_number INTEGER NOT NULL, '
          'position INTEGER NOT NULL, '
          'rule_id TEXT NOT NULL, '
          'PRIMARY KEY (set_id, rep_number, position), '
          'FOREIGN KEY (set_id, rep_number) '
          'REFERENCES entry_reps_v9 (set_id, number) ON DELETE CASCADE '
          ')',
      'INSERT INTO entry_form_events_v9 (set_id, rep_number, position, '
          'rule_id) SELECT set_id, rep_number, position, rule_id '
          'FROM entry_form_events',
      'CREATE TABLE entry_other_sides_v9 ( '
          'set_id INTEGER PRIMARY KEY '
          'REFERENCES entry_sets_v9 (id) ON DELETE CASCADE, '
          "side TEXT NOT NULL CHECK (side IN ('left', 'right')), "
          'done INTEGER NOT NULL CHECK (done IN (0, 1)) '
          ')',
      'INSERT INTO entry_other_sides_v9 (set_id, side, done) '
          'SELECT set_id, side, done FROM entry_other_sides',
      'DROP TABLE entry_form_events',
      'DROP TABLE entry_other_sides',
      'DROP TABLE entry_reps',
      'DROP TABLE entry_sets',
      'ALTER TABLE entry_sets_v9 RENAME TO entry_sets',
      'ALTER TABLE entry_reps_v9 RENAME TO entry_reps',
      'ALTER TABLE entry_form_events_v9 RENAME TO entry_form_events',
      'ALTER TABLE entry_other_sides_v9 RENAME TO entry_other_sides',
      'CREATE TABLE routines ( '
          'id INTEGER PRIMARY KEY, '
          'name TEXT NOT NULL '
          'CHECK (length(name) BETWEEN 1 AND 40 AND name = trim(name)), '
          'created_at_us INTEGER NOT NULL, '
          'updated_at_us INTEGER NOT NULL '
          'CHECK (updated_at_us >= created_at_us) '
          ')',
      'CREATE TABLE routine_steps ( '
          'routine_id INTEGER NOT NULL '
          'REFERENCES routines (id) ON DELETE CASCADE, '
          'position INTEGER NOT NULL CHECK (position BETWEEN 0 AND 11), '
          "exercise_id TEXT NOT NULL CHECK (exercise_id <> ''), "
          'sets INTEGER NOT NULL CHECK (sets BETWEEN 1 AND 5), '
          'reps INTEGER CHECK (reps BETWEEN 1 AND 30), '
          'hold_seconds INTEGER CHECK (hold_seconds BETWEEN 5 AND 60), '
          'rest_seconds INTEGER NOT NULL '
          'CHECK (rest_seconds BETWEEN 0 AND 180 AND rest_seconds % 15 = 0), '
          'CHECK ((reps IS NULL) <> (hold_seconds IS NULL)), '
          'PRIMARY KEY (routine_id, position) '
          ')',
      'CREATE TABLE routine_runs ( '
          'id INTEGER PRIMARY KEY, '
          'routine_id INTEGER '
          'REFERENCES routines (id) ON DELETE SET NULL, '
          "preset_id TEXT CHECK (preset_id <> ''), "
          'routine_name TEXT NOT NULL, '
          'started_at_us INTEGER NOT NULL, '
          'finished_at_us INTEGER '
          'CHECK (finished_at_us IS NULL OR finished_at_us >= started_at_us), '
          'ended_early INTEGER NOT NULL DEFAULT 0 '
          'CHECK (ended_early IN (0, 1)), '
          'CHECK (routine_id IS NULL OR preset_id IS NULL) '
          ')',
      'CREATE INDEX runs_by_start ON routine_runs (started_at_us, id)',
      'CREATE INDEX runs_by_routine ON routine_runs (routine_id)',
      // No ON DELETE on the entry: an entry is only deleted by delete-all,
      // which clears run steps first.
      'CREATE TABLE run_steps ( '
          'run_id INTEGER NOT NULL '
          'REFERENCES routine_runs (id) ON DELETE CASCADE, '
          'position INTEGER NOT NULL CHECK (position BETWEEN 0 AND 11), '
          "exercise_id TEXT NOT NULL CHECK (exercise_id <> ''), "
          'sets INTEGER NOT NULL CHECK (sets BETWEEN 1 AND 5), '
          'reps INTEGER CHECK (reps BETWEEN 1 AND 30), '
          'hold_seconds INTEGER CHECK (hold_seconds BETWEEN 5 AND 60), '
          'rest_seconds INTEGER NOT NULL '
          'CHECK (rest_seconds BETWEEN 0 AND 180 AND rest_seconds % 15 = 0), '
          'outcome TEXT CHECK (outcome IN '
          "('done', 'partlyDone', 'skipped', 'notReached')), "
          'entry_id INTEGER REFERENCES exercise_entries (id), '
          'CHECK ((reps IS NULL) <> (hold_seconds IS NULL)), '
          "CHECK (outcome IS NOT 'done' OR entry_id IS NOT NULL), "
          'CHECK (entry_id IS NULL OR '
          "outcome IN ('done', 'partlyDone')), "
          'PRIMARY KEY (run_id, position) '
          ')',
      'CREATE INDEX run_steps_by_entry ON run_steps (entry_id)',
    ],
    // 10: R3 (D52). The user sets the sets in the dose; D30's set offer is
    // gone, so the per-exercise set levels are dropped with their rows.
    // Entries and their ratings are kept.
    ['DROP TABLE exercise_set_levels'],
    // 11: R6 (D53). A set coached on both sides has one row per side, at
    // the same position: entry_sets is rebuilt without UNIQUE (entry_id,
    // position), children with it, rows kept, as in schema 9. A unique
    // index allows each position once per side, and once only for a set
    // with no coached side.
    [
      'CREATE TABLE entry_sets_v11 ( '
          'id INTEGER PRIMARY KEY, '
          'entry_id INTEGER NOT NULL '
          'REFERENCES exercise_entries (id) ON DELETE CASCADE, '
          'position INTEGER NOT NULL CHECK (position BETWEEN 1 AND 5), '
          'exercise_name TEXT NOT NULL, '
          'started_at_us INTEGER NOT NULL, '
          'finished_at_us INTEGER NOT NULL, '
          'is_hold INTEGER NOT NULL CHECK (is_hold IN (0, 1)), '
          'held_us INTEGER NOT NULL, '
          'coached_side TEXT '
          "CHECK (coached_side IN ('left', 'right')) "
          ')',
      'INSERT INTO entry_sets_v11 (id, entry_id, position, exercise_name, '
          'started_at_us, finished_at_us, is_hold, held_us, coached_side) '
          'SELECT id, entry_id, position, exercise_name, started_at_us, '
          'finished_at_us, is_hold, held_us, coached_side FROM entry_sets',
      'CREATE TABLE entry_reps_v11 ( '
          'set_id INTEGER NOT NULL '
          'REFERENCES entry_sets_v11 (id) ON DELETE CASCADE, '
          'number INTEGER NOT NULL, '
          'completed_at_us INTEGER NOT NULL, '
          'PRIMARY KEY (set_id, number) '
          ')',
      'INSERT INTO entry_reps_v11 (set_id, number, completed_at_us) '
          'SELECT set_id, number, completed_at_us FROM entry_reps',
      'CREATE TABLE entry_form_events_v11 ( '
          'set_id INTEGER NOT NULL, '
          'rep_number INTEGER NOT NULL, '
          'position INTEGER NOT NULL, '
          'rule_id TEXT NOT NULL, '
          'PRIMARY KEY (set_id, rep_number, position), '
          'FOREIGN KEY (set_id, rep_number) '
          'REFERENCES entry_reps_v11 (set_id, number) ON DELETE CASCADE '
          ')',
      'INSERT INTO entry_form_events_v11 (set_id, rep_number, position, '
          'rule_id) SELECT set_id, rep_number, position, rule_id '
          'FROM entry_form_events',
      'CREATE TABLE entry_other_sides_v11 ( '
          'set_id INTEGER PRIMARY KEY '
          'REFERENCES entry_sets_v11 (id) ON DELETE CASCADE, '
          "side TEXT NOT NULL CHECK (side IN ('left', 'right')), "
          'done INTEGER NOT NULL CHECK (done IN (0, 1)) '
          ')',
      'INSERT INTO entry_other_sides_v11 (set_id, side, done) '
          'SELECT set_id, side, done FROM entry_other_sides',
      'DROP TABLE entry_form_events',
      'DROP TABLE entry_other_sides',
      'DROP TABLE entry_reps',
      'DROP TABLE entry_sets',
      'ALTER TABLE entry_sets_v11 RENAME TO entry_sets',
      'ALTER TABLE entry_reps_v11 RENAME TO entry_reps',
      'ALTER TABLE entry_form_events_v11 RENAME TO entry_form_events',
      'ALTER TABLE entry_other_sides_v11 RENAME TO entry_other_sides',
      "CREATE UNIQUE INDEX entry_set_sides ON entry_sets "
          "(entry_id, position, IFNULL(coached_side, ''))",
    ],
    // 12: D57. A run says whether it was a single exercise started on its
    // own (RO-1): History's Routines view leaves those out. Runs stored
    // before have no flag; one is taken as a single exercise if it has one
    // step, no routine and no preset, and its name is that step's
    // exercise's ("Wall slide" for wall_slide), as Routine.single names it.
    // Unsaved routines never run, but a saved one-step routine so named and
    // since deleted (routine_id SET NULL) would be taken as one: rare, and
    // it only moves its runs out of the Routines view.
    [
      'ALTER TABLE routine_runs ADD COLUMN single INTEGER NOT NULL '
          'DEFAULT 0 CHECK (single IN (0, 1))',
      'UPDATE routine_runs SET single = 1 '
          'WHERE routine_id IS NULL AND preset_id IS NULL '
          'AND (SELECT COUNT(*) FROM run_steps s '
          'WHERE s.run_id = routine_runs.id) = 1 '
          "AND REPLACE(LOWER(routine_name), ' ', '_') = "
          '(SELECT s.exercise_id FROM run_steps s '
          'WHERE s.run_id = routine_runs.id)',
    ],
  ];

  static int get schemaVersion => migrations.length;

  /// Every table, children first.
  static const tables = [
    'run_steps',
    'routine_runs',
    'routine_steps',
    'routines',
    'entry_other_sides',
    'entry_form_events',
    'entry_reps',
    'entry_sets',
    'exercise_entries',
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
    final store = SqliteUserDataStore._(db);
    // On app start: a run left in progress was closed mid-run (D51). If
    // that fails, the runs stay in progress until the next start; the
    // history must stay usable rather than fall back to memory.
    try {
      await store.routineRuns.closeUnfinished();
    } on DatabaseException catch (_) {}
    return store;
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

  @override
  final RoutineRepository routines;

  @override
  final RoutineRunRepository routineRuns;

  Future<void> close() => _db.close();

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
}
