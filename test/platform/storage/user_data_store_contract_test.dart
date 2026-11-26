/// One contract for every [UserDataStore] (D24): the in-memory fake the
/// widget tests use and the SQLite store the app ships, so the fake cannot
/// drift from the real thing.
///
/// Covers HE-1 (sessions round-trip and keep their order), FC-7 (rep-level
/// form flags with rule ids), RE-5 (each programme keeps its rule-table
/// version), RE-6 / D30 (feel ratings and set levels) and HE-3 / NF-5
/// (delete-all leaves nothing, settings included).
library;

import 'dart:convert';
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

/// A store and settings under test, plus how to reopen them as the app
/// does after a restart (null where the store cannot outlive the process).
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
      final dir = Directory.systemTemp.createTempSync('user_data_store_');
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

  test('the in-memory fallback also deletes the unopened database file '
      '(HE-3)', () async {
    var deleted = 0;
    final store = InMemoryUserDataStore(alsoDelete: () async => deleted++);
    await store.saveProgramme(_programme('p1'));
    await store.deleteAll();
    expect(deleted, 1);
    expect(await store.latestProgramme(), isNull);
  });

  test('SqliteUserDataStore.deleteFile removes the database file', () async {
    final dir = Directory.systemTemp.createTempSync('sqlite_delete_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/test.db';
    final db = await SqliteUserDataStore.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await db.saveProgramme(_programme('p1'));
    await db.close();
    expect(File(path).existsSync(), isTrue);
    await SqliteUserDataStore.deleteFile(
      factory: databaseFactoryFfi,
      path: path,
    );
    expect(File(path).existsSync(), isFalse);
  });
}

final _t0 = DateTime(2026, 11, 20, 9, 15, 30, 123, 456);

ProgrammeExercise _exercise(String id, {int sets = 2, bool hold = false}) =>
    ProgrammeExercise(
      exerciseId: id,
      name: 'Name of $id',
      region: 'shoulders',
      block: ExerciseBlock.strengthening,
      sets: sets,
      reps: hold ? null : 8,
      holdSeconds: hold ? 20 : null,
      perSide: hold,
      reasons: ['Because you said A.', 'And B.'],
      estimatedSeconds: 120,
    );

SavedProgramme _programme(
  String id, {
  DateTime? at,
  String version = 'rules-1',
}) => SavedProgramme(
  id: id,
  createdAt: at ?? _t0,
  intake: IntakeResponse(
    answeredAt: (at ?? _t0).subtract(const Duration(minutes: 2)),
    regions: {'shoulders', 'hips'},
    redFlagAnswers: {'rf1': false, 'rf2': false},
    answers: {'time': 'long', 'shoulders_more': 'yes'},
  ),
  programme: Programme(
    ruleTableVersion: version,
    sessionSeconds: 900,
    exercises: [_exercise('wall_slide'), _exercise('hold', hold: true)],
    omittedForTime: ['w_pull'],
    omittedWithoutCoaching: ['push_up_plus'],
  ),
);

/// A rep set whose reps carry [flags] (one list of rule ids per rep).
CompletedSet _reps(
  String exerciseId,
  DateTime finishedAt, {
  List<List<String>> flags = const [[], [], []],
  Side? coachedSide,
  SelfReportedSide? selfReported,
}) => CompletedSet(
  coachedSide: coachedSide,
  selfReported: selfReported,
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: finishedAt.subtract(const Duration(seconds: 75)),
  finishedAt: finishedAt,
  isHold: false,
  held: Duration.zero,
  reps: [
    for (final (i, f) in flags.indexed)
      RepResult(
        number: i + 1,
        completedAt: Duration(microseconds: 1700001 * (i + 1)),
        flaggedRules: f,
      ),
  ],
);

CompletedSet _hold(DateTime finishedAt) => CompletedSet(
  exerciseId: 'hold',
  exerciseName: 'Name of hold',
  startedAt: finishedAt.subtract(const Duration(seconds: 40)),
  finishedAt: finishedAt,
  isHold: true,
  held: const Duration(seconds: 20, microseconds: 345678),
  reps: const [],
);

void _expectSameProgramme(SavedProgramme? actual, SavedProgramme expected) {
  expect(actual, isNotNull);
  expect(actual!.id, expected.id);
  expect(actual.createdAt, expected.createdAt);
  expect(actual.programme, expected.programme);
  expect(actual.ruleTableVersion, expected.ruleTableVersion);
  expect(actual.intake.toJson(), expected.intake.toJson());
}

List<Map<String, Object?>> _json(List<SessionRecord> s) => [
  for (final r in s) r.toJson(),
];

void _contract(_Factory create) {
  late _Subject subject;
  late UserDataStore store;

  setUp(() async {
    subject = await create();
    store = subject.store;
  });
  tearDown(() async => subject.close?.call());

  test('a new store is empty', () async {
    expect(await store.latestProgramme(), isNull);
    expect(await store.sessions(), isEmpty);
    expect(await store.latestSession(), isNull);
  });

  group('programmes', () {
    test('round-trip with intake, date and every programme field', () async {
      final p = _programme('p1');
      await store.saveProgramme(p);
      _expectSameProgramme(await store.programme('p1'), p);
      _expectSameProgramme(await store.latestProgramme(), p);
      expect(await store.programme('nope'), isNull);
    });

    test(
      'each keeps the rule-table version it was built from (RE-5)',
      () async {
        await store.saveProgramme(_programme('old', version: 'rules-1'));
        await store.saveProgramme(
          _programme(
            'new',
            version: 'rules-2',
            at: _t0.add(const Duration(days: 1)),
          ),
        );
        expect((await store.programme('old'))!.ruleTableVersion, 'rules-1');
        expect((await store.programme('new'))!.ruleTableVersion, 'rules-2');
      },
    );

    test('latest is the newest by creation date, not by save order', () async {
      final newer = _programme('b', at: _t0.add(const Duration(hours: 1)));
      await store.saveProgramme(newer);
      await store.saveProgramme(_programme('a'));
      _expectSameProgramme(await store.latestProgramme(), newer);
    });

    test('same creation date: the one saved last is latest', () async {
      await store.saveProgramme(_programme('first'));
      await store.saveProgramme(_programme('second'));
      expect((await store.latestProgramme())!.id, 'second');
    });

    test('an id is stored once', () async {
      await store.saveProgramme(_programme('p1'));
      await expectLater(
        store.saveProgramme(_programme('p1', version: 'other')),
        throwsArgumentError,
      );
      expect((await store.programme('p1'))!.ruleTableVersion, 'rules-1');
    });
  });

  group('sessions (HE-1)', () {
    setUp(() => store.saveProgramme(_programme('p1')));

    test('round-trip every set field, rep sets and holds', () async {
      final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
      final sets = [
        _reps('wall_slide', _t0.add(const Duration(minutes: 2))),
        _hold(_t0.add(const Duration(minutes: 4))),
        _reps('wall_slide', _t0.add(const Duration(minutes: 6))),
      ];
      for (final s in sets) {
        await store.addSet(id, s);
      }
      final back = (await store.sessions()).single;
      expect(back.id, id);
      expect(back.programmeId, 'p1');
      expect(back.startedAt, _t0);
      expect(back.completed, isFalse);
      expect(
        [for (final s in back.sets) s.toJson()],
        [for (final s in sets) s.toJson()],
      );
      expect(back.duration, const Duration(minutes: 6));
      expect(
        back.sets[1].held,
        const Duration(seconds: 20, microseconds: 345678),
      );
    });

    test(
      'rep-level form flags keep rep, rule ids and rule order (FC-7)',
      () async {
        final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
        await store.addSet(
          id,
          _reps(
            'wall_slide',
            _t0.add(const Duration(minutes: 1)),
            flags: [
              [],
              ['trunk_lean', 'elbow_drop'],
              [],
              ['elbow_drop'],
              [],
            ],
          ),
        );
        final set = (await store.sessions()).single.sets.single;
        expect([for (final r in set.reps) r.number], [1, 2, 3, 4, 5]);
        expect(
          [for (final r in set.reps) r.flaggedRules],
          [
            <String>[],
            ['trunk_lean', 'elbow_drop'],
            <String>[],
            ['elbow_drop'],
            <String>[],
          ],
        );
        expect(set.reps[3].completedAt, const Duration(microseconds: 6800004));
        expect(set.summary.flaggedRepCount, 2);
        expect(set.summary.flaggedRepsByRule, {
          'trunk_lean': 1,
          'elbow_drop': 2,
        });
      },
    );

    test('a set with no reps is kept', () async {
      final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
      await store.addSet(id, _reps('wall_slide', _t0, flags: const []));
      expect((await store.sessions()).single.sets.single.reps, isEmpty);
    });

    test('history is newest first, whatever the save order', () async {
      final days = [3, 1, 4, 2];
      final ids = <int, int>{};
      for (final d in days) {
        ids[d] = await store.startSession(
          programmeId: 'p1',
          startedAt: _t0.add(Duration(days: d)),
        );
        await store.addSet(
          ids[d]!,
          _reps('wall_slide', _t0.add(Duration(days: d, minutes: 1))),
        );
      }
      final history = await store.sessions();
      expect(
        [for (final s in history) s.id],
        [
          for (final d in [4, 3, 2, 1]) ids[d],
        ],
      );
      expect((await store.latestSession())!.id, ids[4]);
    });

    test('same start time: the later session comes first', () async {
      final a = await store.startSession(programmeId: 'p1', startedAt: _t0);
      final b = await store.startSession(programmeId: 'p1', startedAt: _t0);
      expect([for (final s in await store.sessions()) s.id], [b, a]);
    });

    test('sets stay in the order they were added', () async {
      final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
      // Added out of time order: storage order wins, not finish time.
      final later = _reps('b', _t0.add(const Duration(minutes: 9)));
      final earlier = _reps('a', _t0.add(const Duration(minutes: 1)));
      await store.addSet(id, later);
      await store.addSet(id, earlier);
      expect(
        [for (final s in (await store.sessions()).single.sets) s.exerciseId],
        ['b', 'a'],
      );
    });

    test('sets go to their own session only', () async {
      final one = await store.startSession(programmeId: 'p1', startedAt: _t0);
      final two = await store.startSession(
        programmeId: 'p1',
        startedAt: _t0.add(const Duration(days: 1)),
      );
      await store.addSet(one, _reps('a', _t0));
      await store.addSet(two, _hold(_t0.add(const Duration(days: 1))));
      final byId = {for (final s in await store.sessions()) s.id: s};
      expect([for (final s in byId[one]!.sets) s.exerciseId], ['a']);
      expect([for (final s in byId[two]!.sets) s.exerciseId], ['hold']);
    });

    test('markCompleted is stored', () async {
      final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
      await store.markCompleted(id);
      expect((await store.sessions()).single.completed, isTrue);
    });

    test('the uncoached side is stored as self-reported, apart from the '
        'measured reps and form events (D29)', () async {
      final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
      final done = _reps(
        'split_squat',
        _t0,
        flags: [
          ['knee_forward'],
          [],
        ],
        selfReported: const SelfReportedSide(side: Side.right, done: true),
      );
      final skipped = _reps(
        'split_squat',
        _t0.add(const Duration(minutes: 2)),
        flags: [[]],
        selfReported: const SelfReportedSide(side: Side.right, done: false),
      );
      final plain = _reps('wall_slide', _t0.add(const Duration(minutes: 4)));
      for (final s in [done, skipped, plain]) {
        await store.addSet(id, s);
      }

      Future<void> check(UserDataStore from) async {
        final sets = (await from.sessions()).single.sets;
        expect(
          [for (final s in sets) s.toJson()],
          [
            for (final s in [done, skipped, plain]) s.toJson(),
          ],
        );
        expect(sets[0].selfReported, done.selfReported);
        expect(sets[0].reps, hasLength(2));
        expect(sets[0].summary.flaggedRepCount, 1);
        expect(sets[0].countsAsFullSet, isTrue);
        expect(sets[1].selfReported, skipped.selfReported);
        expect(sets[1].reps, hasLength(1));
        expect(sets[1].countsAsFullSet, isFalse);
        expect(sets[2].selfReported, isNull);
      }

      await check(store);
      final reopen = subject.reopen;
      if (reopen != null) await check(await reopen());
    });

    test('a per-side set is stored when its coached side ends, and the '
        'other side joins that same set later (D29)', () async {
      final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
      await store.addSet(id, _reps('wall_slide', _t0));
      final left = _reps(
        'split_squat',
        _t0.add(const Duration(minutes: 2)),
        flags: [
          ['knee_forward'],
          [],
        ],
        coachedSide: Side.left,
      );
      await store.addSet(id, left);

      // As if the app closed during the other side.
      var from = await subject.reopen?.call() ?? store;
      var sets = (await from.sessions()).single.sets;
      expect(sets.last.toJson(), left.toJson());
      expect(sets.last.coachedSide, Side.left);
      expect(sets.last.selfReported, isNull);
      expect(sets.last.countsAsFullSet, isFalse);

      const done = SelfReportedSide(side: Side.right, done: true);
      await from.addOtherSide(id, done);
      from = await subject.reopen?.call() ?? from;
      sets = (await from.sessions()).single.sets;
      expect(sets, hasLength(2));
      expect(sets.first.selfReported, isNull);
      expect(sets.last.toJson(), left.withOtherSide(done).toJson());
      expect(sets.last.countsAsFullSet, isTrue);
      // Still the coached side's measurements only.
      expect(sets.last.reps, hasLength(2));
      expect(sets.last.summary.flaggedRepCount, 1);
    });

    test('addOtherSide needs a last set that waits for its other side '
        '(D29)', () async {
      const right = SelfReportedSide(side: Side.right, done: true);
      await expectLater(store.addOtherSide(999, right), throwsArgumentError);
      final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
      // No set yet.
      await expectLater(store.addOtherSide(id, right), throwsArgumentError);
      // The last set is not per-side, even if an earlier one waits.
      await store.addSet(id, _reps('split_squat', _t0, coachedSide: Side.left));
      await store.addSet(id, _reps('wall_slide', _t0));
      await expectLater(store.addOtherSide(id, right), throwsArgumentError);
      final other = await store.startSession(
        programmeId: 'p1',
        startedAt: _t0.add(const Duration(hours: 1)),
      );
      await store.addSet(
        other,
        _reps('split_squat', _t0, coachedSide: Side.left),
      );
      // The coached side can't be the other side.
      await expectLater(
        store.addOtherSide(
          other,
          const SelfReportedSide(side: Side.left, done: true),
        ),
        throwsArgumentError,
      );
      await store.addOtherSide(other, right);
      // Only once.
      await expectLater(
        store.addOtherSide(
          other,
          const SelfReportedSide(side: Side.right, done: false),
        ),
        throwsArgumentError,
      );
      final byId = {for (final s in await store.sessions()) s.id: s};
      expect([for (final s in byId[id]!.sets) s.selfReported], [null, null]);
      expect(byId[other]!.sets.single.selfReported, right);
    });

    test('finishSession is stored, for that session only (D28)', () async {
      final one = await store.startSession(programmeId: 'p1', startedAt: _t0);
      final two = await store.startSession(
        programmeId: 'p1',
        startedAt: _t0.add(const Duration(hours: 1)),
      );
      await store.addSet(one, _reps('a', _t0));
      final at = _t0.add(const Duration(minutes: 7, microseconds: 3));
      await store.finishSession(one, at);
      final byId = {for (final s in await store.sessions()) s.id: s};
      expect(byId[one]!.finishedAt, at);
      expect(byId[one]!.sets, hasLength(1));
      expect(byId[two]!.finishedAt, isNull);

      final reopen = subject.reopen;
      if (reopen == null) return;
      final reopened = await reopen();
      final again = {for (final s in await reopened.sessions()) s.id: s};
      expect(again[one]!.finishedAt, at);
      expect(again[two]!.finishedAt, isNull);
    });

    test('unknown programme or session is an ArgumentError', () async {
      await expectLater(
        store.startSession(programmeId: 'nope', startedAt: _t0),
        throwsArgumentError,
      );
      await expectLater(store.addSet(999, _hold(_t0)), throwsArgumentError);
      await expectLater(store.markCompleted(999), throwsArgumentError);
      await expectLater(store.finishSession(999, _t0), throwsArgumentError);
      await expectLater(
        store.rateSession(999, FeelRating.tooEasy),
        throwsArgumentError,
      );
      expect(await store.sessions(), isEmpty);
    });
  });

  group('feel rating and set level (D30, RE-6)', () {
    setUp(() async {
      await store.saveProgramme(_programme('p1'));
      await store.saveProgramme(_programme('p2'));
    });

    test('a session has no rating until rated, and each rating is stored '
        'for that session only', () async {
      final one = await store.startSession(programmeId: 'p1', startedAt: _t0);
      final two = await store.startSession(
        programmeId: 'p1',
        startedAt: _t0.add(const Duration(hours: 1)),
      );
      expect((await store.latestSession())!.feelRating, isNull);
      for (final rating in FeelRating.values) {
        await store.rateSession(one, rating);
        final byId = {for (final s in await store.sessions()) s.id: s};
        expect(byId[one]!.feelRating, rating);
        expect(byId[two]!.feelRating, isNull);
      }

      final reopen = subject.reopen;
      if (reopen == null) return;
      final reopened = await reopen();
      final again = {for (final s in await reopened.sessions()) s.id: s};
      expect(again[one]!.feelRating, FeelRating.values.last);
      expect(again[two]!.feelRating, isNull);
    });

    test('a programme starts at 1 set; a saved level is read back for that '
        'programme only and replaces the earlier one', () async {
      expect(await store.setLevel('p1'), SetLevel());
      expect(await store.setLevel('never-stored'), SetLevel());
      await store.saveSetLevel('p1', SetLevel(sets: 1, offerAnsweredAfter: 4));
      await store.saveSetLevel('p1', SetLevel(sets: 2, offerAnsweredAfter: 5));
      expect(
        await store.setLevel('p1'),
        SetLevel(sets: 2, offerAnsweredAfter: 5),
      );
      expect(await store.setLevel('p2'), SetLevel());

      final reopen = subject.reopen;
      if (reopen == null) return;
      final reopened = await reopen();
      expect(
        await reopened.setLevel('p1'),
        SetLevel(sets: 2, offerAnsweredAfter: 5),
      );
    });

    test('a level for an unknown programme is an ArgumentError', () async {
      await expectLater(
        store.saveSetLevel('nope', SetLevel(sets: 2)),
        throwsArgumentError,
      );
    });
  });

  test('a restart keeps programmes and history (HE-1)', () async {
    final reopen = subject.reopen;
    if (reopen == null) return markTestSkipped('in-memory store');
    final p = _programme('p1');
    await store.saveProgramme(p);
    final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
    await store.addSet(
      id,
      _reps(
        'wall_slide',
        _t0,
        flags: [
          ['x'],
          [],
        ],
      ),
    );
    final before = _json(await store.sessions());

    final reopened = await reopen();
    _expectSameProgramme(await reopened.latestProgramme(), p);
    expect(_json(await reopened.sessions()), before);
  });

  group('delete all (HE-3, NF-5)', () {
    Future<void> fill() async {
      await subject.settings.saveOnboarding(
        const OnboardingRecord(
          disclaimerAccepted: true,
          adultConfirmed: true,
          privacyAcknowledged: true,
        ),
      );
      for (final id in ['p1', 'p2']) {
        await store.saveProgramme(_programme(id));
        final s = await store.startSession(programmeId: id, startedAt: _t0);
        await store.addSet(
          s,
          _reps(
            'wall_slide',
            _t0,
            flags: [
              ['rule_a'],
            ],
          ),
        );
        await store.addSet(s, _hold(_t0));
        await store.addSet(
          s,
          _reps(
            'split_squat',
            _t0,
            selfReported: const SelfReportedSide(side: Side.right, done: true),
          ),
        );
        await store.markCompleted(s);
        await store.rateSession(s, FeelRating.aboutRight);
        await store.saveSetLevel(id, SetLevel(sets: 2, offerAnsweredAfter: s));
      }
    }

    test('leaves no programme, intake, session or setting', () async {
      await fill();
      await deleteAllUserData(store, subject.settings);

      expect(await store.latestProgramme(), isNull);
      expect(await store.programme('p1'), isNull);
      expect(await store.programme('p2'), isNull);
      expect(await store.sessions(), isEmpty);
      expect(await store.latestSession(), isNull);
      expect(await store.setLevel('p1'), SetLevel());
      expect(await store.setLevel('p2'), SetLevel());
      expect(await subject.settings.loadOnboarding(), const OnboardingRecord());
    });

    test('nothing comes back after a restart', () async {
      final reopen = subject.reopen;
      if (reopen == null) return markTestSkipped('in-memory store');
      await fill();
      await deleteAllUserData(store, subject.settings);
      final reopened = await reopen();
      expect(await reopened.latestProgramme(), isNull);
      expect(await reopened.sessions(), isEmpty);
      expect(await reopened.setLevel('p1'), SetLevel());
    });

    test('the store works as new afterwards', () async {
      await fill();
      await deleteAllUserData(store, subject.settings);
      final p = _programme('p1');
      await store.saveProgramme(p);
      final id = await store.startSession(programmeId: 'p1', startedAt: _t0);
      await store.addSet(id, _hold(_t0));
      _expectSameProgramme(await store.latestProgramme(), p);
      expect((await store.sessions()).single.sets, hasLength(1));
      expect((await store.sessions()).single.completed, isFalse);
      expect((await store.sessions()).single.feelRating, isNull);
      // The set level saved before delete-all does not come back.
      expect(await store.setLevel('p1'), SetLevel());
    });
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

  test('the schema version is the number of migrations', () async {
    final store = await open();
    await store.close();
    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), SqliteUserDataStore.migrations.length);
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    expect({
      for (final t in tables) t['name'],
    }, SqliteUserDataStore.tables.toSet());
    await db.close();
  });

  test('a version-1 database is upgraded and keeps its history', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          for (final sql in SqliteUserDataStore.migrations.first) {
            await db.execute(sql);
          }
        },
      ),
    );
    await old.insert('programmes', {
      'id': 'p1',
      'created_at_us': _t0.microsecondsSinceEpoch,
      'rule_table_version': 'rules-1',
      'intake_json': jsonEncode(_programme('p1').intake.toJson()),
      'programme_json': jsonEncode(_programme('p1').programme.toJson()),
    });
    final sessionId = await old.insert('sessions', {
      'programme_id': 'p1',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'completed': 1,
    });
    final resultId = await old.insert('exercise_results', {
      'session_id': sessionId,
      'exercise_id': 'wall_slide',
      'exercise_name': 'Name of wall_slide',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'finished_at_us': _t0.microsecondsSinceEpoch,
      'is_hold': 0,
      'held_us': 0,
    });
    await old.insert('reps', {
      'exercise_result_id': resultId,
      'number': 1,
      'completed_at_us': 1000,
    });
    await old.close();

    final store = await open();
    final session = (await store.sessions()).single;
    expect(session.completed, isTrue);
    expect(session.finishedAt, isNull);
    expect(session.sets.single.reps.single.number, 1);
    await store.finishSession(session.id, _t0);
    expect((await store.sessions()).single.finishedAt, _t0);
    await store.close();
  });

  test('a version-3 database gets the coached side of its per-side sets '
      '(D29)', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: (db, _) async {
          for (final step in SqliteUserDataStore.migrations.take(3)) {
            for (final sql in step) {
              await db.execute(sql);
            }
          }
        },
      ),
    );
    await old.insert('programmes', {
      'id': 'p1',
      'created_at_us': _t0.microsecondsSinceEpoch,
      'rule_table_version': 'rules-1',
      'intake_json': jsonEncode(_programme('p1').intake.toJson()),
      'programme_json': jsonEncode(_programme('p1').programme.toJson()),
    });
    final sessionId = await old.insert('sessions', {
      'programme_id': 'p1',
      'started_at_us': _t0.microsecondsSinceEpoch,
    });
    Future<int> result(String exerciseId) => old.insert('exercise_results', {
      'session_id': sessionId,
      'exercise_id': exerciseId,
      'exercise_name': 'Name of $exerciseId',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'finished_at_us': _t0.microsecondsSinceEpoch,
      'is_hold': 0,
      'held_us': 0,
    });
    final perSide = await result('split_squat');
    final rightCoached = await result('split_squat');
    await result('wall_slide');
    await old.insert('self_reported_sides', {
      'exercise_result_id': perSide,
      'side': 'right',
      'done': 1,
    });
    await old.insert('self_reported_sides', {
      'exercise_result_id': rightCoached,
      'side': 'left',
      'done': 0,
    });
    await old.close();

    final store = await open();
    final sets = (await store.sessions()).single.sets;
    expect(
      [for (final s in sets) (s.coachedSide, s.selfReported?.side)],
      [(Side.left, Side.right), (Side.right, Side.left), (null, null)],
    );
    expect([for (final s in sets) s.countsAsFullSet], [true, false, true]);
    await store.close();
  });

  test('a version-4 database is upgraded: sessions keep their history with '
      'no rating, and programmes start at 1 set (D30)', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, _) async {
          for (final step in SqliteUserDataStore.migrations.take(4)) {
            for (final sql in step) {
              await db.execute(sql);
            }
          }
        },
      ),
    );
    await old.insert('programmes', {
      'id': 'p1',
      'created_at_us': _t0.microsecondsSinceEpoch,
      'rule_table_version': 'rules-1',
      'intake_json': jsonEncode(_programme('p1').intake.toJson()),
      'programme_json': jsonEncode(_programme('p1').programme.toJson()),
    });
    await old.insert('sessions', {
      'programme_id': 'p1',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'finished_at_us': _t0.microsecondsSinceEpoch,
    });
    await old.close();

    final store = await open();
    final session = (await store.sessions()).single;
    expect(session.feelRating, isNull);
    expect(session.finishedAt, _t0);
    expect(await store.setLevel('p1'), SetLevel());
    await store.rateSession(session.id, FeelRating.tooHard);
    expect((await store.latestSession())!.feelRating, FeelRating.tooHard);
    await store.close();
  });

  test('the database rejects a rating or set count outside D30', () async {
    final store = await open();
    await store.saveProgramme(_programme('p1'));
    final s = await store.startSession(programmeId: 'p1', startedAt: _t0);
    await store.close();
    final db = await databaseFactoryFfi.openDatabase(path);
    await expectLater(
      db.update('sessions', {'feel_rating': 'fine'}, where: 'id = $s'),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      db.insert('set_levels', {'programme_id': 'p1', 'sets': 3}),
      throwsA(isA<DatabaseException>()),
    );
    await db.close();
  });

  test('a self-reported side adds one row of its own and no rep or form '
      'event rows (D29)', () async {
    final store = await open();
    await store.saveProgramme(_programme('p1'));
    final s = await store.startSession(programmeId: 'p1', startedAt: _t0);
    await store.addSet(
      s,
      _reps(
        'split_squat',
        _t0,
        flags: [
          ['knee_forward'],
          [],
          [],
        ],
        selfReported: const SelfReportedSide(side: Side.right, done: true),
      ),
    );
    await store.close();
    final db = await databaseFactoryFfi.openDatabase(path);
    Future<int> count(String table) async =>
        (await db.rawQuery('SELECT COUNT(*) AS n FROM $table')).single['n']!
            as int;
    expect(await count('reps'), 3);
    expect(await count('form_events'), 1);
    expect(await db.query('self_reported_sides'), [
      {'exercise_result_id': 1, 'side': 'right', 'done': 1},
    ]);
    // Its table has nowhere to put a measurement.
    final columns = await db.rawQuery('PRAGMA table_info(self_reported_sides)');
    expect(
      {for (final c in columns) c['name']},
      {'exercise_result_id', 'side', 'done'},
    );
    await expectLater(
      db.insert('self_reported_sides', {
        'exercise_result_id': 1,
        'side': 'middle',
        'done': 1,
      }),
      throwsA(isA<DatabaseException>()),
    );
    await db.close();
  });

  test('delete all leaves no rows, and no stored text in the file', () async {
    final store = await open();
    await store.saveProgramme(_programme('p1'));
    final s = await store.startSession(programmeId: 'p1', startedAt: _t0);
    await store.addSet(
      s,
      _reps(
        'split_squat',
        _t0,
        selfReported: const SelfReportedSide(side: Side.right, done: false),
      ),
    );
    await store.addSet(
      s,
      _reps(
        'wall_slide',
        _t0,
        flags: [
          ['marker_rule_zq'],
        ],
      ),
    );
    await store.rateSession(s, FeelRating.tooEasy);
    await store.saveSetLevel('p1', SetLevel(sets: 2, offerAnsweredAfter: s));
    expect(_fileHas(path, 'marker_rule_zq'), isTrue);

    await store.deleteAll();
    await store.close();

    final db = await databaseFactoryFfi.openDatabase(path);
    for (final table in SqliteUserDataStore.tables) {
      expect(await db.rawQuery('SELECT * FROM $table'), isEmpty, reason: table);
    }
    await db.close();
    for (final marker in ['marker_rule_zq', 'Name of wall_slide', 'rules-1']) {
      expect(_fileHas(path, marker), isFalse, reason: marker);
    }
  });
}

bool _fileHas(String path, String text) {
  final bytes = File(path).readAsBytesSync();
  final files = [
    bytes,
    ...[
      for (final s in ['-wal', '-journal'])
        if (File('$path$s').existsSync()) File('$path$s').readAsBytesSync(),
    ],
  ];
  final needle = text.codeUnits;
  for (final b in files) {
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
