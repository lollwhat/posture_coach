/// Posture checks in every [UserDataStore] (HE-5, D31, D24): the in-memory
/// fake and the SQLite store keep the same contract. Covers round-trip and
/// order, a restart (HE-1), delete-all (HE-3, NF-5) and that only values are
/// stored, never images or landmarks (NF-4).
library;

import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/platform/storage/sqlite_user_data_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _t0 = DateTime(2026, 11, 28, 9, 15, 30, 123, 456);

SavedPostureCheck _check(
  double head, {
  Duration after = Duration.zero,
  Side side = Side.left,
  double shoulder = 0.081,
  int captures = 3,
}) => SavedPostureCheck(
  checkedAt: _t0.add(after),
  nearSide: side,
  captures: captures,
  values: {
    PostureMeasure.headAngle: head,
    PostureMeasure.shoulderAheadOfHip: shoulder,
  },
);

void main() {
  sqfliteFfiInit();

  final implementations =
      <
        String,
        Future<
          ({
            UserDataStore store,
            Future<UserDataStore> Function()? reopen,
            Future<void> Function()? close,
          })
        >
        Function()
      >{
        'in-memory fake': () async =>
            (store: InMemoryUserDataStore(), reopen: null, close: null),
        'SQLite': () async {
          final dir = Directory.systemTemp.createTempSync('posture_store_');
          final path = '${dir.path}/test.db';
          var db = await SqliteUserDataStore.open(
            factory: databaseFactoryFfi,
            path: path,
          );
          return (
            store: db as UserDataStore,
            reopen: () async {
              await db.close();
              return db = await SqliteUserDataStore.open(
                factory: databaseFactoryFfi,
                path: path,
              );
            },
            close: () async {
              await db.close();
              dir.deleteSync(recursive: true);
            },
          );
        },
      };

  for (final MapEntry(key: name, value: create) in implementations.entries) {
    group(name, () {
      late UserDataStore store;
      Future<UserDataStore> Function()? reopen;
      Future<void> Function()? close;

      setUp(() async {
        final s = await create();
        store = s.store;
        reopen = s.reopen;
        close = s.close;
      });
      tearDown(() async => close?.call());

      test('a new store has no posture checks', () async {
        expect(await store.postureChecks(), isEmpty);
      });

      test('round-trip every field', () async {
        final c = _check(52.375, side: Side.right, shoulder: -0.0425);
        await store.savePostureCheck(c);
        expect(await store.postureChecks(), [c]);
      });

      test('oldest first by time, then by save order', () async {
        final late = _check(53, after: const Duration(days: 2));
        final early = _check(51);
        final sameA = _check(60, after: const Duration(days: 1));
        final sameB = _check(61, after: const Duration(days: 1));
        for (final c in [late, early, sameA, sameB]) {
          await store.savePostureCheck(c);
        }
        expect(await store.postureChecks(), [early, sameA, sameB, late]);
      });

      test('a restart keeps posture checks (HE-1)', () async {
        final r = reopen;
        if (r == null) return markTestSkipped('in-memory store');
        final c = _check(52);
        await store.savePostureCheck(c);
        expect(await (await r()).postureChecks(), [c]);
      });

      test('delete all leaves no posture check (HE-3)', () async {
        await store.savePostureCheck(_check(52));
        await deleteAllUserData(store, InMemorySettingsRepository());
        expect(await store.postureChecks(), isEmpty);
        await store.savePostureCheck(_check(50));
        expect(await store.postureChecks(), hasLength(1));
        final r = reopen;
        if (r != null) {
          await deleteAllUserData(store, InMemorySettingsRepository());
          expect(await (await r()).postureChecks(), isEmpty);
        }
      });
    });
  }

  group('SQLite only', () {
    late Directory dir;
    late String path;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('posture_sqlite_');
      path = '${dir.path}/test.db';
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test(
      'the tables hold values only, no image or landmark column (NF-4)',
      () async {
        final store = await SqliteUserDataStore.open(
          factory: databaseFactoryFfi,
          path: path,
        );
        await store.close();
        final db = await databaseFactoryFfi.openDatabase(path);
        Future<Set<Object?>> columns(String table) async => {
          for (final c in await db.rawQuery('PRAGMA table_info($table)'))
            c['name'],
        };
        expect(await columns('posture_checks'), {
          'id',
          'checked_at_us',
          'near_side',
          'captures',
        });
        expect(await columns('posture_values'), {
          'check_id',
          'measure',
          'value',
        });
        await expectLater(
          db.insert('posture_checks', {
            'checked_at_us': 0,
            'near_side': 'front',
            'captures': 3,
          }),
          throwsA(isA<DatabaseException>()),
        );
        final id = await db.insert('posture_checks', {
          'checked_at_us': 0,
          'near_side': 'left',
          'captures': 3,
        });
        await expectLater(
          db.insert('posture_values', {
            'check_id': id,
            'measure': 'landmarks',
            'value': 1,
          }),
          throwsA(isA<DatabaseException>()),
        );
        await db.close();
      },
    );

    test('a version-5 database is upgraded and keeps its history', () async {
      final old = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 5,
          onCreate: (db, _) async {
            for (final step in SqliteUserDataStore.migrations.take(5)) {
              for (final sql in step) {
                await db.execute(sql);
              }
            }
          },
        ),
      );
      await old.insert('programmes', {
        'id': 'p1',
        'created_at_us': 0,
        'rule_table_version': 'rules-1',
        'intake_json': '{}',
        'programme_json': '{}',
      });
      await old.close();
      final store = await SqliteUserDataStore.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      expect(await store.postureChecks(), isEmpty);
      await store.savePostureCheck(_check(52));
      expect(await store.postureChecks(), hasLength(1));
      await store.close();
      final db = await databaseFactoryFfi.openDatabase(path);
      expect(
        (await db.query('programmes')).single['id'],
        'p1',
        reason: 'existing rows survive the upgrade',
      );
      await db.close();
    });

    test('delete all leaves no posture rows', () async {
      final store = await SqliteUserDataStore.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      await store.savePostureCheck(_check(52));
      await store.deleteAll();
      await store.close();
      final db = await databaseFactoryFfi.openDatabase(path);
      for (final t in ['posture_checks', 'posture_values']) {
        expect(await db.query(t), isEmpty, reason: t);
      }
      await db.close();
    });
  });
}
