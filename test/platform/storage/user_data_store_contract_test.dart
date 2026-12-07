/// The [UserDataStore] as a whole (D24): the schema of the SQLite store, the
/// upgrade from schema 7 that removes the old programme and session tables
/// (M8, D43(f)), delete-all with onboarding settings for both stores (HE-3,
/// NF-5), the in-memory fallback and the file delete.
///
/// The exercise history itself, its delete-all and the file check for
/// stored text are in exercise_history_contract_test.dart.
library;

import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/platform/storage/shared_preferences_settings_repository.dart';
import 'package:posture_coach/platform/storage/sqlite_user_data_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Tables of the old flow that migration 8 drops (D43(f)).
const _oldTables = [
  'programmes',
  'sessions',
  'exercise_results',
  'reps',
  'form_events',
  'self_reported_sides',
  'set_levels',
];

final _t0 = DateTime(2026, 11, 20, 9, 15, 30, 123, 456);

CompletedSet _set(String exerciseId, DateTime end) => CompletedSet(
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: end.subtract(const Duration(seconds: 75)),
  finishedAt: end,
  isHold: false,
  held: Duration.zero,
  reps: [
    RepResult(
      number: 1,
      completedAt: Duration(seconds: 2),
      flaggedRules: ['rule_a'],
    ),
  ],
);

void main() {
  sqfliteFfiInit();

  group('delete all with settings (HE-3, NF-5)', () {
    final stores =
        <String, Future<(UserDataStore, SettingsRepository)> Function()>{
          'in-memory': () async =>
              (InMemoryUserDataStore(), InMemorySettingsRepository()),
          'SQLite': () async {
            final dir = Directory.systemTemp.createTempSync('user_data_store_');
            SharedPreferences.setMockInitialValues({});
            final store = await SqliteUserDataStore.open(
              factory: databaseFactoryFfi,
              path: '${dir.path}/test.db',
            );
            addTearDown(() async {
              await store.close();
              dir.deleteSync(recursive: true);
            });
            return (store, await SharedPreferencesSettingsRepository.open());
          },
        };
    for (final MapEntry(key: name, value: create) in stores.entries) {
      test('$name: leaves no entry, set level, onboarding record or privacy '
          'choice', () async {
        final (store, settings) = await create();
        await settings.saveOnboarding(
          const OnboardingRecord(
            disclaimerAccepted: true,
            privacyAcknowledged: true,
          ),
        );
        await settings.savePrivacyMode(true);
        final id = await store.exerciseHistory.startEntry(
          _set('wall_slide', _t0),
        );
        await store.exerciseHistory.finishEntry(id, _t0);
        await store.exerciseHistory.saveSetLevel(
          'wall_slide',
          SetLevel(sets: 2, offerAnsweredAfter: id),
        );

        await deleteAllUserData(store, settings);

        expect(await store.exerciseHistory.entries(), isEmpty);
        expect(await store.exerciseHistory.setLevel('wall_slide'), SetLevel());
        expect(await settings.loadOnboarding(), const OnboardingRecord());
        expect(await settings.loadPrivacyMode(), isFalse);
      });
    }
  });

  group('SQLite only', _sqliteOnly);

  test('the in-memory fallback also deletes the unopened database file '
      '(HE-3)', () async {
    var deleted = 0;
    final store = InMemoryUserDataStore(alsoDelete: () async => deleted++);
    await store.exerciseHistory.startEntry(_set('wall_slide', _t0));
    await store.deleteAll();
    expect(deleted, 1);
    expect(await store.exerciseHistory.entries(), isEmpty);
  });

  test('SqliteUserDataStore.deleteFile removes the database file', () async {
    final dir = Directory.systemTemp.createTempSync('sqlite_delete_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/test.db';
    final db = await SqliteUserDataStore.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await db.exerciseHistory.startEntry(_set('wall_slide', _t0));
    await db.close();
    expect(File(path).existsSync(), isTrue);
    await SqliteUserDataStore.deleteFile(
      factory: databaseFactoryFfi,
      path: path,
    );
    expect(File(path).existsSync(), isFalse);
  });
}

void _sqliteOnly() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sqlite_store_');
    path = '${dir.path}/test.db';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<SqliteUserDataStore> open() =>
      SqliteUserDataStore.open(factory: databaseFactoryFfi, path: path);

  Future<Set<Object?>> tableNames(Database db) async => {
    for (final t in await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ))
      t['name'],
  };

  test('the schema version is the number of migrations, and the tables are '
      'the exercise tables only', () async {
    final store = await open();
    await store.close();
    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), SqliteUserDataStore.migrations.length);
    expect(await db.getVersion(), SqliteUserDataStore.schemaVersion);
    expect(await tableNames(db), SqliteUserDataStore.tables.toSet());
    for (final old in _oldTables) {
      expect(SqliteUserDataStore.tables, isNot(contains(old)));
    }
    await db.close();
  });

  test('a version-7 database is upgraded: the old programme and session '
      'tables and their rows are gone; exercise entries and set levels are '
      'kept (D43(f))', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 7,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final step in SqliteUserDataStore.migrations.take(7)) {
            for (final sql in step) {
              await db.execute(sql);
            }
          }
        },
      ),
    );
    // A row in every old table.
    await old.insert('programmes', {
      'id': 'p1',
      'created_at_us': _t0.microsecondsSinceEpoch,
      'rule_table_version': 'rules-1',
      'intake_json': '{}',
      'programme_json': '{}',
    });
    final session = await old.insert('sessions', {
      'programme_id': 'p1',
      'started_at_us': _t0.microsecondsSinceEpoch,
    });
    final result = await old.insert('exercise_results', {
      'session_id': session,
      'exercise_id': 'split_squat',
      'exercise_name': 'Split squat',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'finished_at_us': _t0.microsecondsSinceEpoch,
      'is_hold': 0,
      'held_us': 0,
    });
    await old.insert('reps', {
      'exercise_result_id': result,
      'number': 1,
      'completed_at_us': 1000,
    });
    await old.insert('form_events', {
      'exercise_result_id': result,
      'rep_number': 1,
      'position': 0,
      'rule_id': 'rule_a',
    });
    await old.insert('self_reported_sides', {
      'exercise_result_id': result,
      'side': 'right',
      'done': 1,
    });
    await old.insert('set_levels', {'programme_id': 'p1', 'sets': 2});
    await old.close();

    // Exercise history written by the schema-7 store itself.
    final v7 = await databaseFactoryFfi.openDatabase(path);
    expect(await v7.getVersion(), 7);
    await v7.close();
    final entryId = await _writeEntryAtVersion7(path);

    final store = await open();
    final entry = (await store.exerciseHistory.entries()).single;
    expect(entry.id, entryId);
    expect(entry.exerciseId, 'wall_slide');
    expect(entry.finishedAt, _t0);
    expect(entry.sets.single.reps.single.flaggedRules, ['rule_a']);
    expect(entry.sets.single.coachedSide, Side.left);
    expect(
      entry.sets.single.selfReported,
      const SelfReportedSide(side: Side.right, done: true),
    );
    expect(entry.feelRating, FeelRating.aboutRight);
    expect(
      await store.exerciseHistory.setLevel('wall_slide'),
      SetLevel(sets: 2, offerAnsweredAfter: entryId),
    );
    await store.close();

    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), SqliteUserDataStore.schemaVersion);
    expect(await tableNames(db), SqliteUserDataStore.tables.toSet());
    final indexes = {
      for (final i in await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' "
        "AND name NOT LIKE 'sqlite_autoindex_%'",
      ))
        i['name'],
    };
    expect(indexes, {
      'entries_by_start',
      'entries_by_exercise',
      'runs_by_start',
      'runs_by_routine',
      'run_steps_by_entry',
    });
    await db.close();
  });
}

/// Stores one finished wall slide entry and its set level straight into a
/// schema-7 database at [path], as the M6 store did, and returns the entry
/// id.
Future<int> _writeEntryAtVersion7(String path) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    ),
  );
  final set = _set('wall_slide', _t0);
  final entryId = await db.insert('exercise_entries', {
    'exercise_id': 'wall_slide',
    'exercise_name': set.exerciseName,
    'started_at_us': set.startedAt.microsecondsSinceEpoch,
    'finished_at_us': _t0.microsecondsSinceEpoch,
    'feel_rating': 'aboutRight',
  });
  final setId = await db.insert('entry_sets', {
    'entry_id': entryId,
    'position': 1,
    'exercise_name': set.exerciseName,
    'started_at_us': set.startedAt.microsecondsSinceEpoch,
    'finished_at_us': set.finishedAt.microsecondsSinceEpoch,
    'is_hold': 0,
    'held_us': 0,
    'coached_side': 'left',
  });
  await db.insert('entry_other_sides', {
    'set_id': setId,
    'side': 'right',
    'done': 1,
  });
  await db.insert('entry_reps', {
    'set_id': setId,
    'number': 1,
    'completed_at_us': const Duration(seconds: 2).inMicroseconds,
  });
  await db.insert('entry_form_events', {
    'set_id': setId,
    'rep_number': 1,
    'position': 0,
    'rule_id': 'rule_a',
  });
  await db.insert('exercise_set_levels', {
    'exercise_id': 'wall_slide',
    'sets': 2,
    'offer_answered_after': entryId,
  });
  await db.close();
  return entryId;
}
