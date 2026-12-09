/// One contract for every [ExerciseHistoryRepository] (D24): the in-memory
/// fake inside [InMemoryUserDataStore] and the SQLite tables of
/// [SqliteUserDataStore], so the fake cannot drift from the real
/// thing.
///
/// Covers M6: exercise entries (D40, D43(e), HE-1), their sets with rep
/// form flags (FC-7) and the self-reported other side, Done and Skip (D29),
/// feel ratings (D30; per-exercise set levels went in schema 10, D52),
/// delete-all with
/// settings and the privacy-mode flag (HE-3, NF-5, D43(h)), and the upgrade
/// from schema 6. R6: a second coached side of a per-side set (D53), and
/// the upgrade from schema 10.
library;

import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/exercise_history_repository.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/platform/storage/shared_preferences_settings_repository.dart';
import 'package:posture_coach/platform/storage/sqlite_user_data_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final class _Subject {
  _Subject(this.store, this.settings, {this.reopen, this.close});
  final UserDataStore store;
  final SettingsRepository settings;
  final Future<UserDataStore> Function()? reopen;
  final Future<void> Function()? close;
}

typedef _Factory = Future<_Subject> Function();

void main() {
  sqfliteFfiInit();

  final implementations = <String, _Factory>{
    'in-memory fake': () async =>
        _Subject(InMemoryUserDataStore(), InMemorySettingsRepository()),
    'SQLite': () async {
      final dir = Directory.systemTemp.createTempSync('exercise_history_');
      final path = '${dir.path}/test.db';
      SharedPreferences.setMockInitialValues({});
      var db = await SqliteUserDataStore.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      return _Subject(
        db,
        await SharedPreferencesSettingsRepository.open(),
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
    group(name, () => _contract(create));
  }

  group('SQLite only', _sqliteOnly);
}

final _t0 = DateTime(2026, 12, 4, 9, 15, 30, 123, 456);

/// A rep set of [exerciseId] that ended at [end], one rep per list of rule
/// ids in [flags].
CompletedSet _set(
  String exerciseId,
  DateTime end, {
  List<List<String>> flags = const [[], [], []],
  Side? coachedSide,
  SelfReportedSide? selfReported,
}) => CompletedSet(
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: end.subtract(const Duration(seconds: 75)),
  finishedAt: end,
  isHold: false,
  held: Duration.zero,
  coachedSide: coachedSide,
  selfReported: selfReported,
  reps: [
    for (final (i, f) in flags.indexed)
      RepResult(
        number: i + 1,
        completedAt: Duration(microseconds: 1700001 * (i + 1)),
        flaggedRules: f,
      ),
  ],
);

CompletedSet _hold(String exerciseId, DateTime end) => CompletedSet(
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: end.subtract(const Duration(seconds: 40)),
  finishedAt: end,
  isHold: true,
  held: const Duration(seconds: 20, microseconds: 345678),
  reps: const [],
);

CompletedSet _leftCoached(DateTime end) =>
    _set('split_squat', end, coachedSide: Side.left);

/// Per set: the coached side (null if not per-side) and whether the other
/// side was reported done (true), skipped (false) or not reported (null).
List<(Side?, bool?)> _reported(ExerciseEntry e) => [
  for (final s in e.sets) (s.coachedSide, s.selfReported?.done),
];

const _done = SelfReportedSide(side: Side.right, done: true);
const _skip = SelfReportedSide(side: Side.right, done: false);

Duration _min(int n) => Duration(minutes: n);

Matcher get _argError => throwsA(isA<ArgumentError>());

void _contract(_Factory create) {
  late _Subject subject;
  late ExerciseHistoryRepository history;

  setUp(() async {
    subject = await create();
    history = subject.store.exerciseHistory;
  });
  tearDown(() async => subject.close?.call());

  test('a new store has no entries', () async {
    expect(await history.entries(), isEmpty);
    expect(await history.latestFinishedEntry('wall_slide'), isNull);
  });

  group('entries (D40, D43(e))', () {
    test('an entry is stored with its first set, every field round-trips, '
        'and it starts unfinished and unrated', () async {
      final first = _set(
        'wall_slide',
        _t0,
        flags: [
          ['uneven_elbow_height', 'partial_range'],
          [],
          ['uneven_elbow_height'],
        ],
      );
      final id = await history.startEntry(first);
      expect(id, greaterThan(0));
      final entry = (await history.entries()).single;
      expect(entry.toJson(), {
        'id': id,
        'exerciseId': 'wall_slide',
        'exerciseName': 'Name of wall_slide',
        'startedAtUs': first.startedAt.microsecondsSinceEpoch,
        'finishedAtUs': null,
        'feelRating': null,
        'sets': [first.toJson()],
      });
      expect(entry.totalReps, 3);
      expect(entry.cleanReps, 1);
    });

    test('a hold set round-trips', () async {
      final hold = _hold('hold', _t0);
      await history.startEntry(hold);
      expect(
        (await history.entries()).single.sets.single.toJson(),
        hold.toJson(),
      );
    });

    test('sets follow in order, and an entry takes no more than '
        '${DoseLimits.maxSets} (D52)', () async {
      final sets = [
        for (var i = 0; i < DoseLimits.maxSets; i++)
          _set(
            'wall_slide',
            _t0.add(_min(2 * i)),
            flags: [
              ['x$i'],
            ],
          ),
      ];
      final id = await history.startEntry(sets.first);
      for (final s in sets.skip(1)) {
        await history.addSet(id, s);
      }
      expect(
        [for (final s in (await history.entries()).single.sets) s.toJson()],
        [for (final s in sets) s.toJson()],
      );
      await expectLater(
        history.addSet(id, _set('wall_slide', _t0.add(_min(20)))),
        _argError,
      );
      expect(
        (await history.entries()).single.sets,
        hasLength(DoseLimits.maxSets),
      );
    });

    test('sets go to their own entry only', () async {
      final a = await history.startEntry(_set('wall_slide', _t0));
      final b = await history.startEntry(_set('split_squat', _t0.add(_min(5))));
      await history.addSet(a, _set('wall_slide', _t0.add(_min(2))));
      final byId = {for (final e in await history.entries()) e.id: e};
      expect(byId[a]!.sets, hasLength(2));
      expect(byId[b]!.sets, hasLength(1));
    });

    test('a set of another exercise, a finished entry or an unknown entry '
        'takes no set', () async {
      final id = await history.startEntry(_set('wall_slide', _t0));
      await expectLater(
        history.addSet(id, _set('split_squat', _t0.add(_min(2)))),
        _argError,
      );
      await expectLater(
        history.addSet(id + 99, _set('wall_slide', _t0.add(_min(2)))),
        _argError,
      );
      await history.finishEntry(id, _t0.add(_min(3)));
      await expectLater(
        history.addSet(id, _set('wall_slide', _t0.add(_min(4)))),
        _argError,
      );
      expect((await history.entries()).single.sets, hasLength(1));
    });

    test('an empty exercise id is not stored', () async {
      await expectLater(history.startEntry(_set('', _t0)), _argError);
      expect(await history.entries(), isEmpty);
    });

    test('newest first by start time, whatever the save order; unfinished '
        'entries are listed too', () async {
      final middle = await history.startEntry(_set('wall_slide', _t0));
      final newest = await history.startEntry(
        _set('split_squat', _t0.add(_min(60))),
      );
      final oldest = await history.startEntry(
        _set('wall_slide', _t0.subtract(_min(60))),
      );
      await history.finishEntry(middle, _t0.add(_min(1)));
      expect(
        [for (final e in await history.entries()) e.id],
        [newest, middle, oldest],
      );
    });

    test('same start time: the later entry comes first', () async {
      final a = await history.startEntry(_set('wall_slide', _t0));
      final b = await history.startEntry(_set('split_squat', _t0));
      expect([for (final e in await history.entries()) e.id], [b, a]);
    });
  });

  group('other side of a per-side set (D29)', () {
    test('Done and Skip are stored on the last set, and only there', () async {
      final id = await history.startEntry(_leftCoached(_t0));
      await history.addOtherSide(id, _done);
      await history.addSet(id, _leftCoached(_t0.add(_min(3))));
      expect(_reported((await history.entries()).single), [
        (Side.left, true),
        (Side.left, null),
      ]);
      await history.addOtherSide(id, _skip);
      final entry = (await history.entries()).single;
      expect(_reported(entry), [(Side.left, true), (Side.left, false)]);
      // The other side adds no measured reps.
      expect(entry.totalReps, 6);
    });

    test('the other side may still be reported after the entry is '
        'finished', () async {
      final id = await history.startEntry(_leftCoached(_t0));
      await history.finishEntry(id, _t0);
      await history.addOtherSide(id, _done);
      expect(_reported((await history.entries()).single), [(Side.left, true)]);
    });

    test('a per-side set may be stored with its other side already '
        'reported', () async {
      await history.startEntry(
        _set('split_squat', _t0, coachedSide: Side.left, selfReported: _skip),
      );
      expect(_reported((await history.entries()).single), [(Side.left, false)]);
    });

    test('a set that is not per-side, the coached side itself, a second '
        'report or an unknown entry is an ArgumentError', () async {
      final plain = await history.startEntry(_set('wall_slide', _t0));
      await expectLater(history.addOtherSide(plain, _done), _argError);
      final perSide = await history.startEntry(_leftCoached(_t0));
      await expectLater(
        history.addOtherSide(
          perSide,
          const SelfReportedSide(side: Side.left, done: true),
        ),
        _argError,
      );
      await history.addOtherSide(perSide, _skip);
      await expectLater(history.addOtherSide(perSide, _done), _argError);
      await expectLater(history.addOtherSide(perSide + 99, _done), _argError);
      final byId = {for (final e in await history.entries()) e.id: e};
      expect(_reported(byId[plain]!), [(null, null)]);
      expect(_reported(byId[perSide]!), [(Side.left, false)]);
    });
  });

  group('second coached side of a per-side set (R6, D53)', () {
    CompletedSet right(DateTime end, {String id = 'split_squat'}) => _set(
      id,
      end,
      flags: const [
        [],
        ['partial_depth'],
      ],
      coachedSide: Side.right,
    );

    test('is stored on the last set, with its own reps and form events, '
        'and the next set follows it', () async {
      final id = await history.startEntry(_leftCoached(_t0));
      await history.addSecondSide(id, right(_t0.add(_min(1))));
      await history.addSet(id, _leftCoached(_t0.add(_min(3))));
      final entry = (await history.entries()).single;
      expect(entry.sets, hasLength(2));
      final first = entry.sets.first;
      expect(first.coachedSide, Side.left);
      expect(first.reps, hasLength(3));
      expect(first.secondSide!.coachedSide, Side.right);
      expect(first.secondSide!.reps, hasLength(2));
      expect(first.secondSide!.reps.last.flaggedRules, ['partial_depth']);
      expect(first.secondSide!.finishedAt, _t0.add(_min(1)));
      expect(entry.sets.last.secondSide, isNull);
      expect(entry.totalReps, 3 + 2 + 3);
      expect(
        (await history.latestFinishedEntry('split_squat')),
        isNull,
        reason: 'not finished yet',
      );
      await history.finishEntry(id, _t0.add(_min(4)));
      expect(
        (await history.latestFinishedEntry('split_squat'))!.toJson(),
        (await history.entries()).single.toJson(),
      );
    });

    test('a set of five with both sides each still has five sets', () async {
      final id = await history.startEntry(_leftCoached(_t0));
      await history.addSecondSide(id, right(_t0));
      for (var i = 1; i < DoseLimits.maxSets; i++) {
        await history.addSet(id, _leftCoached(_t0.add(_min(i))));
        await history.addSecondSide(id, right(_t0.add(_min(i))));
      }
      final entry = (await history.entries()).single;
      expect(entry.sets, hasLength(DoseLimits.maxSets));
      expect(entry.sets.every((s) => s.secondSide != null), isTrue);
      await expectLater(
        history.addSet(id, _leftCoached(_t0.add(_min(9)))),
        _argError,
      );
    });

    test('the same side, a second time, after a self-reported side, on a '
        'set with no coached side, of another exercise, on a finished or '
        'unknown entry is an ArgumentError', () async {
      final plain = await history.startEntry(_set('wall_slide', _t0));
      await expectLater(history.addSecondSide(plain, right(_t0)), _argError);

      final perSide = await history.startEntry(_leftCoached(_t0));
      await expectLater(
        history.addSecondSide(perSide, _leftCoached(_t0)),
        _argError,
      );
      await expectLater(
        history.addSecondSide(perSide, right(_t0, id: 'wall_slide')),
        _argError,
      );
      await history.addSecondSide(perSide, right(_t0));
      await expectLater(history.addSecondSide(perSide, right(_t0)), _argError);

      final reported = await history.startEntry(_leftCoached(_t0));
      await history.addOtherSide(reported, _done);
      await expectLater(history.addSecondSide(reported, right(_t0)), _argError);

      // A hold side on a rep set; a self-paced side after a second side.
      final both = await history.startEntry(_leftCoached(_t0));
      await expectLater(
        history.addSecondSide(
          both,
          CompletedSet(
            exerciseId: 'split_squat',
            exerciseName: 'Split squat',
            startedAt: _t0,
            finishedAt: _t0,
            isHold: true,
            held: const Duration(seconds: 5),
            reps: const [],
            coachedSide: Side.right,
          ),
        ),
        _argError,
      );
      await history.addSecondSide(both, right(_t0));
      await expectLater(history.addOtherSide(both, _done), _argError);
      expect(
        (await history.entries())
            .firstWhere((e) => e.id == both)
            .sets
            .single
            .secondSide
            ?.reps,
        hasLength(2),
      );

      final finished = await history.startEntry(_leftCoached(_t0));
      await history.finishEntry(finished, _t0);
      await expectLater(history.addSecondSide(finished, right(_t0)), _argError);
      await expectLater(history.addSecondSide(9999, right(_t0)), _argError);

      final byId = {for (final e in await history.entries()) e.id: e};
      expect(byId[plain]!.sets.single.secondSide, isNull);
      expect(byId[perSide]!.sets.single.secondSide!.reps, hasLength(2));
      expect(byId[reported]!.sets.single.secondSide, isNull);
      expect(byId[finished]!.sets.single.secondSide, isNull);
    });
  });

  group('finish and rating (D30)', () {
    test('finish is stored for that entry only', () async {
      final a = await history.startEntry(_set('wall_slide', _t0));
      final b = await history.startEntry(_set('wall_slide', _t0));
      await history.finishEntry(a, _t0.add(_min(2)));
      final byId = {for (final e in await history.entries()) e.id: e};
      expect(byId[a]!.finishedAt, _t0.add(_min(2)));
      expect(byId[b]!.isFinished, isFalse);
    });

    test('finishing twice, before the start or an unknown entry is an '
        'ArgumentError', () async {
      final id = await history.startEntry(_set('wall_slide', _t0));
      final start = _set('wall_slide', _t0).startedAt;
      await expectLater(
        history.finishEntry(id, start.subtract(const Duration(seconds: 1))),
        _argError,
      );
      await expectLater(history.finishEntry(id + 99, _t0), _argError);
      await history.finishEntry(id, start);
      await expectLater(history.finishEntry(id, _t0), _argError);
      expect((await history.entries()).single.finishedAt, start);
    });

    test('a rating is stored before or after finishing, and a new rating '
        'replaces it', () async {
      final id = await history.startEntry(_set('wall_slide', _t0));
      expect((await history.entries()).single.feelRating, isNull);
      await history.rateEntry(id, FeelRating.tooHard);
      expect((await history.entries()).single.feelRating, FeelRating.tooHard);
      await history.finishEntry(id, _t0);
      await history.rateEntry(id, FeelRating.aboutRight);
      expect(
        (await history.entries()).single.feelRating,
        FeelRating.aboutRight,
      );
      await expectLater(
        history.rateEntry(id + 99, FeelRating.tooEasy),
        _argError,
      );
    });
  });

  group('latest finished entry (M3, #41)', () {
    test('is the exercise\'s latest finished entry; a newer unfinished run '
        'and other exercises do not hide it', () async {
      final older = await history.startEntry(_set('wall_slide', _t0));
      await history.finishEntry(older, _t0.add(_min(1)));
      final earned = await history.startEntry(
        _set('wall_slide', _t0.add(_min(30))),
      );
      await history.finishEntry(earned, _t0.add(_min(31)));
      // Abandoned after its first set.
      await history.startEntry(_set('wall_slide', _t0.add(_min(60))));
      final other = await history.startEntry(
        _set('split_squat', _t0.add(_min(90))),
      );
      await history.finishEntry(other, _t0.add(_min(91)));

      expect((await history.latestFinishedEntry('wall_slide'))!.id, earned);
      expect((await history.latestFinishedEntry('split_squat'))!.id, other);
      expect(await history.latestFinishedEntry('hold'), isNull);
    });

    test('goes by finish time, then id, not by start time', () async {
      final startedFirst = await history.startEntry(_set('wall_slide', _t0));
      final startedLater = await history.startEntry(
        _set('wall_slide', _t0.add(_min(1))),
      );
      await history.finishEntry(startedFirst, _t0.add(_min(10)));
      await history.finishEntry(startedLater, _t0.add(_min(5)));
      expect(
        (await history.latestFinishedEntry('wall_slide'))!.id,
        startedFirst,
      );
      final tie = await history.startEntry(_set('wall_slide', _t0));
      await history.finishEntry(tie, _t0.add(_min(10)));
      expect((await history.latestFinishedEntry('wall_slide'))!.id, tie);
    });

    test('an unfinished entry alone gives none', () async {
      await history.startEntry(_set('wall_slide', _t0));
      expect(await history.latestFinishedEntry('wall_slide'), isNull);
    });
  });

  test('a restart keeps entries', () async {
    final reopen = subject.reopen;
    if (reopen == null) return; // The fake does not outlive the process.
    final id = await history.startEntry(_leftCoached(_t0));
    await history.addOtherSide(id, _done);
    await history.rateEntry(id, FeelRating.tooEasy);
    await history.finishEntry(id, _t0);
    final before = [for (final e in await history.entries()) e.toJson()];

    final reopened = (await reopen()).exerciseHistory;
    expect([for (final e in await reopened.entries()) e.toJson()], before);
  });

  group('delete all (HE-3, NF-5)', () {
    test('leaves no entry or setting, privacy mode included', () async {
      final id = await history.startEntry(_leftCoached(_t0));
      await history.addOtherSide(id, _skip);
      await history.rateEntry(id, FeelRating.tooEasy);
      await history.finishEntry(id, _t0);
      await subject.settings.savePrivacyMode(true);

      await deleteAllUserData(subject.store, subject.settings);

      expect(await history.entries(), isEmpty);
      expect(await history.latestFinishedEntry('split_squat'), isNull);
      expect(await subject.settings.loadPrivacyMode(), isFalse);
    });

    test('nothing comes back after a restart', () async {
      final reopen = subject.reopen;
      if (reopen == null) return;
      await history.startEntry(_set('wall_slide', _t0));
      await subject.store.deleteAll();
      final reopened = (await reopen()).exerciseHistory;
      expect(await reopened.entries(), isEmpty);
    });

    test('the store works as new afterwards', () async {
      await history.startEntry(_set('wall_slide', _t0));
      await subject.store.deleteAll();
      final id = await history.startEntry(_set('wall_slide', _t0));
      await history.addSet(id, _set('wall_slide', _t0.add(_min(2))));
      await history.finishEntry(id, _t0.add(_min(3)));
      expect((await history.entries()).single.sets, hasLength(2));
      expect((await history.latestFinishedEntry('wall_slide'))!.id, id);
    });
  });

  group('privacy mode setting (D43(h))', () {
    test('is off until chosen, and the choice is read back', () async {
      expect(await subject.settings.loadPrivacyMode(), isFalse);
      await subject.settings.savePrivacyMode(true);
      expect(await subject.settings.loadPrivacyMode(), isTrue);
      await subject.settings.savePrivacyMode(false);
      expect(await subject.settings.loadPrivacyMode(), isFalse);
    });

    test('clear() turns it off', () async {
      await subject.settings.savePrivacyMode(true);
      await subject.settings.clear();
      expect(await subject.settings.loadPrivacyMode(), isFalse);
    });
  });
}

void _sqliteOnly() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sqlite_history_');
    path = '${dir.path}/test.db';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<SqliteUserDataStore> open() =>
      SqliteUserDataStore.open(factory: databaseFactoryFfi, path: path);

  Future<int> count(Database db, String table) async =>
      (await db.rawQuery('SELECT COUNT(*) AS n FROM $table')).single['n']!
          as int;

  test('a version-6 database is upgraded: the posture tables and their rows '
      'are gone, and the exercise history is empty and works', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 6,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final step in SqliteUserDataStore.migrations.take(6)) {
            for (final sql in step) {
              await db.execute(sql);
            }
          }
        },
      ),
    );
    final check = await old.insert('posture_checks', {
      'checked_at_us': _t0.microsecondsSinceEpoch,
      'near_side': 'left',
      'captures': 3,
    });
    await old.insert('posture_values', {
      'check_id': check,
      'measure': 'headAngle',
      'value': 12.5,
    });
    await old.insert('programmes', {
      'id': 'p1',
      'created_at_us': _t0.microsecondsSinceEpoch,
      'rule_table_version': 'rules-1',
      'intake_json': '{}',
      'programme_json': '{}',
    });
    await old.insert('sessions', {
      'programme_id': 'p1',
      'started_at_us': _t0.microsecondsSinceEpoch,
    });
    await old.close();

    final store = await open();
    expect(await store.exerciseHistory.entries(), isEmpty);
    final id = await store.exerciseHistory.startEntry(_set('wall_slide', _t0));
    await store.exerciseHistory.finishEntry(id, _t0);
    expect(
      (await store.exerciseHistory.latestFinishedEntry('wall_slide'))!.id,
      id,
    );
    await store.close();

    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), SqliteUserDataStore.schemaVersion);
    final tables = {
      for (final t in await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ))
        t['name'],
    };
    expect(tables, isNot(contains('posture_checks')));
    expect(tables, isNot(contains('posture_values')));
    expect(tables, SqliteUserDataStore.tables.toSet());
    await db.close();
  });

  test('a version-10 database is upgraded to 11 (R6): sets, reps, form '
      'events and other sides are kept, and a set takes a second coached '
      'side', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 10,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final step in SqliteUserDataStore.migrations.take(10)) {
            for (final sql in step) {
              await db.execute(sql);
            }
          }
        },
      ),
    );
    final entryId = await old.insert('exercise_entries', {
      'exercise_id': 'split_squat',
      'exercise_name': 'Split squat',
      'started_at_us': _t0.microsecondsSinceEpoch,
    });
    final setId = await old.insert('entry_sets', {
      'entry_id': entryId,
      'position': 1,
      'exercise_name': 'Split squat',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'finished_at_us': _t0.add(_min(1)).microsecondsSinceEpoch,
      'is_hold': 0,
      'held_us': 0,
      'coached_side': 'left',
    });
    await old.insert('entry_reps', {
      'set_id': setId,
      'number': 1,
      'completed_at_us': 1000000,
    });
    await old.insert('entry_form_events', {
      'set_id': setId,
      'rep_number': 1,
      'position': 0,
      'rule_id': 'partial_depth',
    });
    await old.insert('entry_other_sides', {
      'set_id': setId,
      'side': 'right',
      'done': 1,
    });
    final plainId = await old.insert('exercise_entries', {
      'exercise_id': 'wall_slide',
      'exercise_name': 'Wall slide',
      'started_at_us': _t0.add(_min(5)).microsecondsSinceEpoch,
    });
    await old.insert('entry_sets', {
      'entry_id': plainId,
      'position': 1,
      'exercise_name': 'Wall slide',
      'started_at_us': _t0.add(_min(5)).microsecondsSinceEpoch,
      'finished_at_us': _t0.add(_min(6)).microsecondsSinceEpoch,
      'is_hold': 0,
      'held_us': 0,
    });
    await old.close();

    final store = await open();
    final byId = {
      for (final e in await store.exerciseHistory.entries()) e.id: e,
    };
    final kept = byId[entryId]!.sets.single;
    expect(kept.coachedSide, Side.left);
    expect(kept.reps.single.flaggedRules, ['partial_depth']);
    expect(kept.selfReported, _done);
    expect(byId[plainId]!.sets.single.coachedSide, isNull);
    // A new per-side set takes its second side.
    final id = await store.exerciseHistory.startEntry(_leftCoached(_t0));
    await store.exerciseHistory.addSecondSide(
      id,
      _set('split_squat', _t0, coachedSide: Side.right),
    );
    expect(
      (await store.exerciseHistory.entries())
          .firstWhere((e) => e.id == id)
          .sets
          .single
          .secondSide
          ?.coachedSide,
      Side.right,
    );
    await store.close();

    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), SqliteUserDataStore.schemaVersion);
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    await db.close();
  });

  test('the database allows one row per set position and side (R6)', () async {
    final store = await open();
    final plain = await store.exerciseHistory.startEntry(
      _set('wall_slide', _t0),
    );
    final perSide = await store.exerciseHistory.startEntry(_leftCoached(_t0));
    await store.close();
    final db = await databaseFactoryFfi.openDatabase(path);
    Map<String, Object?> row(int entry, String? side) => {
      'entry_id': entry,
      'position': 1,
      'exercise_name': 'x',
      'started_at_us': 0,
      'finished_at_us': 0,
      'is_hold': 0,
      'held_us': 0,
      'coached_side': side,
    };
    Future<void> rejects(Future<Object?> f) =>
        expectLater(f, throwsA(isA<DatabaseException>()));
    await rejects(db.insert('entry_sets', row(plain, null)));
    await rejects(db.insert('entry_sets', row(perSide, 'left')));
    await db.insert('entry_sets', row(perSide, 'right'));
    await rejects(db.insert('entry_sets', row(perSide, 'right')));
    await db.close();
  });

  test('the database rejects values outside D30 and D29', () async {
    final store = await open();
    final id = await store.exerciseHistory.startEntry(_set('wall_slide', _t0));
    await store.close();
    final db = await databaseFactoryFfi.openDatabase(path);
    Future<void> rejects(Future<Object?> f) =>
        expectLater(f, throwsA(isA<DatabaseException>()));
    await rejects(
      db.update('exercise_entries', {'feel_rating': 'fine'}, where: 'id = $id'),
    );
    await rejects(
      db.update('exercise_entries', {
        'finished_at_us': _t0.subtract(_min(10)).microsecondsSinceEpoch,
      }, where: 'id = $id'),
    );
    await rejects(
      db.insert('exercise_entries', {
        'exercise_id': '',
        'exercise_name': 'x',
        'started_at_us': 0,
      }),
    );
    await rejects(
      db.insert('entry_sets', {
        'entry_id': id,
        'position': DoseLimits.maxSets + 1,
        'exercise_name': 'x',
        'started_at_us': 0,
        'finished_at_us': 0,
        'is_hold': 0,
        'held_us': 0,
      }),
    );
    await rejects(
      db.insert('entry_other_sides', {
        'set_id': 1,
        'side': 'middle',
        'done': 1,
      }),
    );
    await db.close();
  });

  test('a self-reported side adds one row of its own and no rep or form '
      'event rows (D29)', () async {
    final store = await open();
    final id = await store.exerciseHistory.startEntry(
      _set(
        'split_squat',
        _t0,
        coachedSide: Side.left,
        flags: [
          ['partial_depth'],
          [],
          [],
        ],
      ),
    );
    await store.exerciseHistory.addOtherSide(id, _done);
    await store.close();
    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await count(db, 'entry_reps'), 3);
    expect(await count(db, 'entry_form_events'), 1);
    expect(await db.query('entry_other_sides'), [
      {'set_id': 1, 'side': 'right', 'done': 1},
    ]);
    final columns = await db.rawQuery('PRAGMA table_info(entry_other_sides)');
    expect({for (final c in columns) c['name']}, {'set_id', 'side', 'done'});
    await db.close();
  });

  test(
    'delete all leaves no exercise rows, and no stored text in the file',
    () async {
      final store = await open();
      final history = store.exerciseHistory;
      final id = await history.startEntry(
        _set(
          'marker_exercise_zq',
          _t0,
          flags: [
            ['marker_rule_zq'],
          ],
          coachedSide: Side.left,
        ),
      );
      await history.addOtherSide(id, _skip);
      await history.rateEntry(id, FeelRating.tooEasy);
      await history.finishEntry(id, _t0);
      expect(_fileHas(path, 'marker_rule_zq'), isTrue);

      await store.deleteAll();
      await store.close();

      final db = await databaseFactoryFfi.openDatabase(path);
      for (final table in SqliteUserDataStore.tables) {
        expect(await count(db, table), 0, reason: table);
      }
      await db.close();
      for (final marker in ['marker_rule_zq', 'marker_exercise_zq']) {
        expect(_fileHas(path, marker), isFalse, reason: marker);
      }
    },
  );
}

bool _fileHas(String path, String text) {
  final needle = text.codeUnits;
  for (final f in [path, '$path-wal', '$path-journal']) {
    if (!File(f).existsSync()) continue;
    final b = File(f).readAsBytesSync();
    outer:
    for (var i = 0; i + needle.length <= b.length; i++) {
      for (var j = 0; j < needle.length; j++) {
        if (b[i + j] != needle[j]) continue outer;
      }
      return true;
    }
  }
  return false;
}
