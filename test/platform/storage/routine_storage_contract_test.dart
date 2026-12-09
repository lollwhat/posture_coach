/// One contract for the routine stores of every [UserDataStore] (R2, D51):
/// [RoutineRepository] and [RoutineRunRepository] in the in-memory fake
/// and in the SQLite tables of schema 9, so the fake cannot drift from the
/// real thing.
///
/// Covers routines saved, reloaded, renamed and deleted (RO-2); runs with
/// every step outcome (RO-4); a run left in progress closed as unfinished
/// on the next start (D51); delete-all (HE-3); and the upgrade from schema
/// 8 with the exercise history kept and the set cap lifted (D52).
library;

import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/routine_run_repository.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/platform/storage/sqlite_user_data_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final class _Subject {
  _Subject(this.store, {this.reopen, this.close});
  final UserDataStore store;
  final Future<UserDataStore> Function()? reopen;
  final Future<void> Function()? close;
}

typedef _Factory = Future<_Subject> Function();

void main() {
  sqfliteFfiInit();

  final implementations = <String, _Factory>{
    'in-memory fake': () async => _Subject(InMemoryUserDataStore()),
    'SQLite': () async {
      final dir = Directory.systemTemp.createTempSync('routine_storage_');
      final path = '${dir.path}/test.db';
      var db = await SqliteUserDataStore.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      return _Subject(
        db,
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

final _t0 = DateTime(2026, 12, 8, 18, 30, 15, 123, 456);

Duration _min(int n) => Duration(minutes: n);

Matcher get _argError => throwsA(isA<ArgumentError>());

Dose _reps(int sets, int reps, {int rest = 30}) =>
    Dose(sets: sets, reps: reps, restSeconds: rest);

Dose _hold(int sets, int seconds) =>
    Dose(sets: sets, holdSeconds: seconds, restSeconds: 45);

/// Wall slide twice (duplicates allowed) around a hold.
Routine _routine({String name = 'Morning'}) => Routine(
  name: name,
  steps: [
    RoutineStep(exerciseId: 'wall_slide', dose: _reps(3, 12)),
    RoutineStep(exerciseId: 'side_plank', dose: _hold(2, 30)),
    RoutineStep(exerciseId: 'wall_slide', dose: _reps(1, 8, rest: 0)),
  ],
);

CompletedSet _set(String exerciseId, DateTime end) => CompletedSet(
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: end.subtract(const Duration(seconds: 60)),
  finishedAt: end,
  isHold: false,
  held: Duration.zero,
  reps: [
    RepResult(
      number: 1,
      completedAt: const Duration(seconds: 2),
      flaggedRules: const ['rule_a'],
    ),
  ],
);

/// What [r] holds, comparable with `==`.
List<Object> _routineValue(Routine r) => [r.id, r.name, r.isPreset, ...r.steps];

/// What [step] holds, comparable with `==`.
Object _stepValue(StoredRunStep step) =>
    (step.step, step.outcome, step.entry?.id);

void _contract(_Factory create) {
  late _Subject subject;
  late UserDataStore store;

  setUp(() async {
    subject = await create();
    store = subject.store;
  });
  tearDown(() async => subject.close?.call());

  test('a new store has no routines and no runs', () async {
    expect(await store.routines.list(), isEmpty);
    expect(await store.routines.get(1), isNull);
    expect(await store.routineRuns.runs(), isEmpty);
  });

  group('routines (RO-2)', () {
    test('a routine is saved and read back with every step in order, '
        'duplicates and holds included', () async {
      final id = await store.routines.save(_routine(), _t0);
      expect(id, greaterThan(0));
      final stored = (await store.routines.get(id))!;
      expect(_routineValue(stored), _routineValue(_routine().copyWith(id: id)));
      expect([for (final r in await store.routines.list()) r.id], [id]);
    });

    test('saving a stored routine replaces its name and steps', () async {
      final id = await store.routines.save(_routine(), _t0);
      final changed = Routine(
        id: id,
        name: 'Evening',
        steps: [RoutineStep(exerciseId: 'side_plank', dose: _hold(5, 60))],
      );
      expect(await store.routines.save(changed, _t0.add(_min(1))), id);
      expect(
        _routineValue((await store.routines.get(id))!),
        _routineValue(changed),
      );
      expect(await store.routines.list(), hasLength(1));
    });

    test('listed most recently saved or renamed first', () async {
      final a = await store.routines.save(_routine(name: 'A'), _t0);
      final b = await store.routines.save(
        _routine(name: 'B'),
        _t0.add(_min(1)),
      );
      final c = await store.routines.save(_routine(name: 'C'), _t0);
      expect([for (final r in await store.routines.list()) r.id], [b, c, a]);
      await store.routines.rename(a, 'A2', _t0.add(_min(2)));
      expect([for (final r in await store.routines.list()) r.id], [a, b, c]);
    });

    test('rename trims the name and keeps the steps', () async {
      final id = await store.routines.save(_routine(), _t0);
      await store.routines.rename(id, '  Lunch break  ', _t0.add(_min(1)));
      final stored = (await store.routines.get(id))!;
      expect(stored.name, 'Lunch break');
      expect(stored.steps, _routine().steps);
    });

    test('a preset, an unknown id, a bad name or a time before creation is '
        'refused and changes nothing', () async {
      final id = await store.routines.save(_routine(), _t0);
      final preset = Routine(
        name: 'Preset',
        isPreset: true,
        steps: _routine().steps,
      );
      await expectLater(store.routines.save(preset, _t0), _argError);
      await expectLater(
        store.routines.save(_routine().copyWith(id: id + 99), _t0),
        _argError,
      );
      await expectLater(
        store.routines.save(
          _routine(name: 'Later').copyWith(id: id),
          _t0.subtract(_min(1)),
        ),
        _argError,
      );
      await expectLater(store.routines.rename(id + 99, 'X', _t0), _argError);
      await expectLater(store.routines.rename(id, '   ', _t0), _argError);
      await expectLater(
        store.routines.rename(id, 'x' * (Routine.maxNameLength + 1), _t0),
        _argError,
      );
      await expectLater(
        store.routines.rename(id, 'Y', _t0.subtract(_min(1))),
        _argError,
      );
      await expectLater(store.routines.delete(id + 99), _argError);
      expect(
        [for (final r in await store.routines.list()) _routineValue(r)],
        [_routineValue(_routine().copyWith(id: id))],
      );
    });

    test('delete removes the routine; its runs stay with the name they '
        'were started under and no routine id', () async {
      final id = await store.routines.save(_routine(), _t0);
      final routine = (await store.routines.get(id))!;
      final run = await store.routineRuns.startRun(routine, _t0);
      await store.routines.rename(id, 'Renamed', _t0.add(_min(1)));
      expect((await store.routineRuns.runs()).single.routineId, id);

      await store.routines.delete(id);

      expect(await store.routines.get(id), isNull);
      expect(await store.routines.list(), isEmpty);
      final stored = (await store.routineRuns.runs()).single;
      expect(stored.id, run);
      expect(stored.routineId, isNull);
      expect(stored.routineName, 'Morning');
      expect(stored.steps, hasLength(3));
    });
  });

  group('runs (RO-4)', () {
    /// A stored entry of [exerciseId] that ended at [end].
    Future<int> entry(String exerciseId, DateTime end) async {
      final id = await store.exerciseHistory.startEntry(_set(exerciseId, end));
      await store.exerciseHistory.finishEntry(id, end);
      return id;
    }

    test('a finished run stores every step\'s dose, outcome and entry; a '
        'skipped step has none', () async {
      final routineId = await store.routines.save(_routine(), _t0);
      final routine = (await store.routines.get(routineId))!;
      final run = await store.routineRuns.startRun(routine, _t0);
      final first = await entry('wall_slide', _t0.add(_min(2)));
      final third = await entry('wall_slide', _t0.add(_min(6)));
      await store.routineRuns.recordStep(
        run,
        0,
        StepOutcome(StepResult.done, entryId: first),
      );
      await store.routineRuns.recordStep(
        run,
        1,
        StepOutcome(StepResult.skipped),
      );
      await store.routineRuns.recordStep(
        run,
        2,
        StepOutcome(StepResult.partlyDone, entryId: third),
      );
      await store.routineRuns.finishRun(run, _t0.add(_min(7)));

      final stored = (await store.routineRuns.runs()).single;
      expect(stored.id, run);
      expect(stored.routineId, routineId);
      expect(stored.presetId, isNull);
      expect(stored.routineName, 'Morning');
      expect(stored.startedAt, _t0);
      expect(stored.finishedAt, _t0.add(_min(7)));
      expect(stored.status, RunStatus.finished);
      expect(
        [for (final s in stored.steps) _stepValue(s)],
        [
          (
            routine.steps[0],
            StepOutcome(StepResult.done, entryId: first),
            first,
          ),
          (routine.steps[1], StepOutcome(StepResult.skipped), null),
          (
            routine.steps[2],
            StepOutcome(StepResult.partlyDone, entryId: third),
            third,
          ),
        ],
      );
      final storedEntry = stored.steps.first.entry!;
      expect(storedEntry.exerciseId, 'wall_slide');
      expect(storedEntry.sets.single.reps.single.flaggedRules, ['rule_a']);
    });

    test('ended early: the current step is partly done without an entry, '
        'the rest not reached', () async {
      final run = await store.routineRuns.startRun(_routine(), _t0);
      await store.routineRuns.recordStep(
        run,
        0,
        StepOutcome(StepResult.partlyDone),
      );
      await store.routineRuns.endEarly(run, _t0.add(_min(1)));

      final stored = (await store.routineRuns.runs()).single;
      expect(stored.status, RunStatus.endedEarly);
      expect(stored.finishedAt, _t0.add(_min(1)));
      expect(stored.routineId, isNull);
      expect(
        [for (final s in stored.steps) s.outcome],
        [
          StepOutcome(StepResult.partlyDone),
          StepOutcome(StepResult.notReached),
          StepOutcome(StepResult.notReached),
        ],
      );
    });

    test('a run in progress has steps without outcomes', () async {
      final run = await store.routineRuns.startRun(_routine(), _t0);
      await store.routineRuns.recordStep(
        run,
        0,
        StepOutcome(StepResult.skipped),
      );
      final stored = (await store.routineRuns.runs()).single;
      expect(stored.id, run);
      expect(stored.status, RunStatus.inProgress);
      expect(stored.finishedAt, isNull);
      expect(
        [for (final s in stored.steps) s.outcome],
        [StepOutcome(StepResult.skipped), null, null],
      );
    });

    test('a preset run keeps its preset id; a single exercise has neither '
        'id', () async {
      final preset = Routine(
        name: 'Upper back',
        isPreset: true,
        steps: _routine().steps,
      );
      final p = await store.routineRuns.startRun(
        preset,
        _t0,
        presetId: 'upper_back',
      );
      final single = Routine(
        name: 'Wall slide',
        steps: [RoutineStep(exerciseId: 'wall_slide', dose: _reps(1, 10))],
      );
      final s = await store.routineRuns.startRun(single, _t0.add(_min(1)));
      final runs = await store.routineRuns.runs();
      expect(
        [for (final r in runs) (r.id, r.routineId, r.presetId)],
        [(s, null, null), (p, null, 'upper_back')],
      );
      expect(runs.first.routineName, 'Wall slide');
    });

    test('runs are listed newest first by start time, then id', () async {
      final a = await store.routineRuns.startRun(_routine(), _t0);
      final b = await store.routineRuns.startRun(
        _routine(),
        _t0.subtract(_min(5)),
      );
      final c = await store.routineRuns.startRun(_routine(), _t0);
      expect([for (final r in await store.routineRuns.runs()) r.id], [c, a, b]);
    });

    test('a bad start is refused and stores nothing', () async {
      final preset = Routine(
        name: 'Upper back',
        isPreset: true,
        steps: _routine().steps,
      );
      await expectLater(store.routineRuns.startRun(preset, _t0), _argError);
      await expectLater(
        store.routineRuns.startRun(preset, _t0, presetId: ''),
        _argError,
      );
      await expectLater(
        store.routineRuns.startRun(_routine(), _t0, presetId: 'upper_back'),
        _argError,
      );
      await expectLater(
        store.routineRuns.startRun(_routine().copyWith(id: 42), _t0),
        _argError,
      );
      expect(await store.routineRuns.runs(), isEmpty);
    });

    test('steps are recorded once each, in order, with an entry of their '
        'own exercise', () async {
      final run = await store.routineRuns.startRun(_routine(), _t0);
      final plank = await entry('side_plank', _t0.add(_min(1)));
      await expectLater(
        store.routineRuns.recordStep(run, 1, StepOutcome(StepResult.skipped)),
        _argError,
      );
      await expectLater(
        store.routineRuns.recordStep(run, -1, StepOutcome(StepResult.skipped)),
        _argError,
      );
      await expectLater(
        store.routineRuns.recordStep(
          run,
          0,
          StepOutcome(StepResult.done, entryId: plank),
        ),
        _argError,
      );
      await expectLater(
        store.routineRuns.recordStep(
          run,
          0,
          StepOutcome(StepResult.done, entryId: plank + 99),
        ),
        _argError,
      );
      await expectLater(
        store.routineRuns.recordStep(
          run + 99,
          0,
          StepOutcome(StepResult.skipped),
        ),
        _argError,
      );
      await store.routineRuns.recordStep(
        run,
        0,
        StepOutcome(StepResult.skipped),
      );
      await expectLater(
        store.routineRuns.recordStep(run, 0, StepOutcome(StepResult.skipped)),
        _argError,
      );
      await store.routineRuns.recordStep(
        run,
        1,
        StepOutcome(StepResult.done, entryId: plank),
      );
      await expectLater(
        store.routineRuns.recordStep(run, 3, StepOutcome(StepResult.skipped)),
        _argError,
      );
      expect(
        [
          for (final s in (await store.routineRuns.runs()).single.steps)
            s.outcome,
        ],
        [
          StepOutcome(StepResult.skipped),
          StepOutcome(StepResult.done, entryId: plank),
          null,
        ],
      );
    });

    test('finish needs every outcome and a time not before the start; an '
        'over run takes nothing more', () async {
      final run = await store.routineRuns.startRun(_routine(), _t0);
      await store.routineRuns.recordStep(
        run,
        0,
        StepOutcome(StepResult.skipped),
      );
      await expectLater(
        store.routineRuns.finishRun(run, _t0.add(_min(1))),
        _argError,
      );
      await store.routineRuns.recordStep(
        run,
        1,
        StepOutcome(StepResult.skipped),
      );
      await store.routineRuns.recordStep(
        run,
        2,
        StepOutcome(StepResult.skipped),
      );
      await expectLater(
        store.routineRuns.finishRun(run, _t0.subtract(_min(1))),
        _argError,
      );
      await expectLater(
        store.routineRuns.endEarly(run, _t0.subtract(_min(1))),
        _argError,
      );
      await expectLater(store.routineRuns.finishRun(run + 99, _t0), _argError);
      await store.routineRuns.finishRun(run, _t0.add(_min(1)));
      await expectLater(
        store.routineRuns.finishRun(run, _t0.add(_min(2))),
        _argError,
      );
      await expectLater(
        store.routineRuns.endEarly(run, _t0.add(_min(2))),
        _argError,
      );
      final stored = (await store.routineRuns.runs()).single;
      expect(stored.status, RunStatus.finished);
      expect(stored.finishedAt, _t0.add(_min(1)));
    });

    test(
      'closing unfinished runs: the current step becomes partly done, '
      'later ones not reached; runs that are over are untouched (D51)',
      () async {
        final open = await store.routineRuns.startRun(_routine(), _t0);
        await store.routineRuns.recordStep(
          open,
          0,
          StepOutcome(StepResult.done, entryId: await entry('wall_slide', _t0)),
        );
        final fresh = await store.routineRuns.startRun(_routine(), _t0);
        final ended = await store.routineRuns.startRun(_routine(), _t0);
        await store.routineRuns.endEarly(ended, _t0.add(_min(1)));

        expect(await store.routineRuns.closeUnfinished(), 2);
        expect(await store.routineRuns.closeUnfinished(), 0);

        final runs = {for (final r in await store.routineRuns.runs()) r.id: r};
        expect(runs[open]!.status, RunStatus.unfinished);
        expect(runs[open]!.finishedAt, isNull);
        expect(
          [for (final s in runs[open]!.steps) s.outcome?.result],
          [StepResult.done, StepResult.partlyDone, StepResult.notReached],
        );
        expect(runs[fresh]!.status, RunStatus.unfinished);
        expect(
          [for (final s in runs[fresh]!.steps) s.outcome],
          [
            StepOutcome(StepResult.partlyDone),
            StepOutcome(StepResult.notReached),
            StepOutcome(StepResult.notReached),
          ],
        );
        expect(runs[ended]!.status, RunStatus.endedEarly);
        expect(runs[ended]!.finishedAt, _t0.add(_min(1)));
        await expectLater(
          store.routineRuns.recordStep(
            open,
            1,
            StepOutcome(StepResult.skipped),
          ),
          _argError,
        );
      },
    );

    test(
      'a single exercise is stored as single; a routine, one-step or '
      'preset, is not; single needs a one-step unsaved routine (D57)',
      () async {
        final wall = RoutineStep(exerciseId: 'wall_slide', dose: _reps(1, 10));
        final single = await store.routineRuns.startRun(
          Routine(name: 'Wall slide', steps: [wall]),
          _t0,
          single: true,
        );
        // Same name and step, started as a routine: not single.
        final oneStep = await store.routineRuns.startRun(
          Routine(name: 'Wall slide', steps: [wall]),
          _t0.add(_min(1)),
        );
        final routine = await store.routineRuns.startRun(
          _routine(),
          _t0.add(_min(2)),
        );
        final singles = {
          for (final r in await store.routineRuns.runs()) r.id: r.single,
        };
        expect(singles, {single: true, oneStep: false, routine: false});

        // Two steps, a preset, a saved routine: not a single exercise.
        await expectLater(
          store.routineRuns.startRun(_routine(), _t0, single: true),
          _argError,
        );
        await expectLater(
          store.routineRuns.startRun(
            Routine(name: 'Preset', isPreset: true, steps: [wall]),
            _t0,
            presetId: 'p',
            single: true,
          ),
          _argError,
        );
        final saved = await store.routines.save(
          Routine(name: 'Saved', steps: [wall]),
          _t0,
        );
        await expectLater(
          store.routineRuns.startRun(
            (await store.routines.get(saved))!,
            _t0,
            single: true,
          ),
          _argError,
        );
        expect(await store.routineRuns.runs(), hasLength(3));
      },
    );

    test('a step linked to its entry before its outcome keeps that entry '
        'when the run is closed unfinished (D51)', () async {
      final run = await store.routineRuns.startRun(_routine(), _t0);
      await store.routineRuns.recordStep(
        run,
        0,
        StepOutcome(StepResult.skipped),
      );
      // Its first set stored, the entry not finished: the app closes.
      final entryId = await store.exerciseHistory.startEntry(
        _set('side_plank', _t0),
      );
      await store.routineRuns.linkEntry(run, 1, entryId);
      final open = (await store.routineRuns.runs()).single;
      expect(open.status, RunStatus.inProgress);
      expect(open.steps[1].outcome, isNull);

      await store.routineRuns.closeUnfinished();

      final closed = (await store.routineRuns.runs()).single;
      expect(closed.status, RunStatus.unfinished);
      expect(closed.steps.map(_stepValue), [
        (_routine().steps[0], StepOutcome(StepResult.skipped), null),
        (
          _routine().steps[1],
          StepOutcome(StepResult.partlyDone, entryId: entryId),
          entryId,
        ),
        (_routine().steps[2], StepOutcome(StepResult.notReached), null),
      ]);
    });

    test('linkEntry checks the run, the step and the entry as recordStep '
        'does; the outcome then stores its own entry', () async {
      final run = await store.routineRuns.startRun(_routine(), _t0);
      final wall = await entry('wall_slide', _t0);
      final plank = await entry('side_plank', _t0);
      // Another exercise's entry, an unknown one, a later step, a
      // missing run.
      await expectLater(store.routineRuns.linkEntry(run, 0, plank), _argError);
      await expectLater(store.routineRuns.linkEntry(run, 0, 999), _argError);
      await expectLater(store.routineRuns.linkEntry(run, 1, plank), _argError);
      await expectLater(store.routineRuns.linkEntry(999, 0, wall), _argError);

      await store.routineRuns.linkEntry(run, 0, wall);
      await store.routineRuns.recordStep(
        run,
        0,
        StepOutcome(StepResult.done, entryId: wall),
      );
      // A step with an outcome can no longer be linked.
      await expectLater(store.routineRuns.linkEntry(run, 0, wall), _argError);
      await store.routineRuns.endEarly(run, _t0.add(_min(1)));
      await expectLater(store.routineRuns.linkEntry(run, 1, plank), _argError);

      final stored = (await store.routineRuns.runs()).single;
      expect(stored.steps.map(_stepValue), [
        (
          _routine().steps[0],
          StepOutcome(StepResult.done, entryId: wall),
          wall,
        ),
        (_routine().steps[1], StepOutcome(StepResult.notReached), null),
        (_routine().steps[2], StepOutcome(StepResult.notReached), null),
      ]);
    });
  });

  test('ending a run early without recording its linked step makes that '
      'step not reached, without its entry, in both stores', () async {
    final run = await store.routineRuns.startRun(_routine(), _t0);
    final entryId = await store.exerciseHistory.startEntry(
      _set('wall_slide', _t0),
    );
    await store.routineRuns.linkEntry(run, 0, entryId);
    await store.routineRuns.endEarly(run, _t0.add(_min(1)));
    final stored = (await store.routineRuns.runs()).single;
    expect(stored.status, RunStatus.endedEarly);
    expect(stored.steps.map(_stepValue), [
      for (final step in _routine().steps)
        (step, StepOutcome(StepResult.notReached), null),
    ]);
  });

  test('a restart keeps a linked step\'s entry when it closes the run left '
      'in progress (D51)', () async {
    final reopen = subject.reopen;
    if (reopen == null) return; // The fake does not outlive the process.
    final run = await store.routineRuns.startRun(_routine(), _t0);
    final entryId = await store.exerciseHistory.startEntry(
      _set('wall_slide', _t0),
    );
    await store.routineRuns.linkEntry(run, 0, entryId);

    final reopened = await reopen();

    final closed = (await reopened.routineRuns.runs()).single;
    expect(closed.status, RunStatus.unfinished);
    expect(
      closed.steps.first.outcome,
      StepOutcome(StepResult.partlyDone, entryId: entryId),
    );
    expect(closed.steps.first.entry?.id, entryId);
  });

  test('a restart keeps routines and runs, and closes a run left in '
      'progress as unfinished (D51)', () async {
    final reopen = subject.reopen;
    if (reopen == null) return; // The fake does not outlive the process.
    final id = await store.routines.save(_routine(), _t0);
    final done = await store.routineRuns.startRun(
      (await store.routines.get(id))!,
      _t0,
    );
    for (var i = 0; i < 3; i++) {
      await store.routineRuns.recordStep(
        done,
        i,
        StepOutcome(StepResult.skipped),
      );
    }
    await store.routineRuns.finishRun(done, _t0.add(_min(1)));
    final open = await store.routineRuns.startRun(_routine(), _t0.add(_min(2)));
    await store.routineRuns.recordStep(
      open,
      0,
      StepOutcome(StepResult.skipped),
    );

    final reopened = await reopen();

    expect(
      [for (final r in await reopened.routines.list()) _routineValue(r)],
      [_routineValue(_routine().copyWith(id: id))],
    );
    final runs = {for (final r in await reopened.routineRuns.runs()) r.id: r};
    expect(runs[done]!.status, RunStatus.finished);
    expect(runs[done]!.routineId, id);
    expect(runs[open]!.status, RunStatus.unfinished);
    expect(
      [for (final s in runs[open]!.steps) s.outcome?.result],
      [StepResult.skipped, StepResult.partlyDone, StepResult.notReached],
    );
  });

  group('delete all (HE-3, NF-5)', () {
    Future<void> fill() async {
      final id = await store.routines.save(_routine(), _t0);
      final run = await store.routineRuns.startRun(
        (await store.routines.get(id))!,
        _t0,
      );
      final entryId = await store.exerciseHistory.startEntry(
        _set('wall_slide', _t0),
      );
      await store.routineRuns.recordStep(
        run,
        0,
        StepOutcome(StepResult.done, entryId: entryId),
      );
      await store.routineRuns.endEarly(run, _t0.add(_min(1)));
    }

    test('leaves no routine, run or entry', () async {
      await fill();
      await store.deleteAll();
      expect(await store.routines.list(), isEmpty);
      expect(await store.routineRuns.runs(), isEmpty);
      expect(await store.exerciseHistory.entries(), isEmpty);
    });

    test('nothing comes back after a restart', () async {
      final reopen = subject.reopen;
      if (reopen == null) return;
      await fill();
      await store.deleteAll();
      final reopened = await reopen();
      expect(await reopened.routines.list(), isEmpty);
      expect(await reopened.routineRuns.runs(), isEmpty);
    });

    test('the store works as new afterwards', () async {
      await fill();
      await store.deleteAll();
      final id = await store.routines.save(_routine(), _t0);
      final run = await store.routineRuns.startRun(
        (await store.routines.get(id))!,
        _t0,
      );
      await store.routineRuns.endEarly(run, _t0);
      expect(await store.routines.list(), hasLength(1));
      expect((await store.routineRuns.runs()).single.id, run);
    });
  });
}

void _sqliteOnly() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('routine_sqlite_');
    path = '${dir.path}/test.db';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<SqliteUserDataStore> open() =>
      SqliteUserDataStore.open(factory: databaseFactoryFfi, path: path);

  test('a version-11 database is upgraded to 12 (D57): a one-step run '
      'without routine or preset, named after its exercise, becomes single; '
      'every other run does not', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 11,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final step in SqliteUserDataStore.migrations.take(11)) {
            for (final sql in step) {
              await db.execute(sql);
            }
          }
        },
      ),
    );
    Future<int> run(
      String name,
      List<String> exercises, {
      String? presetId,
    }) async {
      final id = await old.insert('routine_runs', {
        'preset_id': presetId,
        'routine_name': name,
        'started_at_us': _t0.microsecondsSinceEpoch,
        'finished_at_us': _t0.add(_min(1)).microsecondsSinceEpoch,
      });
      for (final (i, e) in exercises.indexed) {
        await old.insert('run_steps', {
          'run_id': id,
          'position': i,
          'exercise_id': e,
          'sets': 1,
          'reps': 10,
          'rest_seconds': 30,
          'outcome': 'skipped',
        });
      }
      return id;
    }

    final wall = await run('Wall slide', ['wall_slide']);
    final split = await run('Split squat', ['split_squat']);
    final named = await run('Morning', ['wall_slide']);
    final other = await run('Split squat', ['wall_slide']);
    final two = await run('Wall slide', ['wall_slide', 'wall_slide']);
    final preset = await run('Wall slide', ['wall_slide'], presetId: 'p');
    await old.close();

    final store = await open();
    final singles = {
      for (final r in await store.routineRuns.runs()) r.id: r.single,
    };
    expect(singles, {
      wall: true,
      split: true,
      named: false,
      other: false,
      two: false,
      preset: false,
    });
    await store.close();
  });

  Future<int> count(Database db, String table) async =>
      (await db.rawQuery('SELECT COUNT(*) AS n FROM $table')).single['n']!
          as int;

  test('a version-8 database is upgraded through 9: the exercise history '
      'is kept, entries take up to ${DoseLimits.maxSets} sets, and the '
      'exercise tables still cascade (D52)', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 8,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final step in SqliteUserDataStore.migrations.take(8)) {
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
      'finished_at_us': _t0.add(_min(5)).microsecondsSinceEpoch,
      'feel_rating': 'aboutRight',
    });
    for (final position in [1, 2]) {
      final setId = await old.insert('entry_sets', {
        'entry_id': entryId,
        'position': position,
        'exercise_name': 'Split squat',
        'started_at_us': _t0.microsecondsSinceEpoch,
        'finished_at_us': _t0.add(_min(position)).microsecondsSinceEpoch,
        'is_hold': 0,
        'held_us': 0,
        'coached_side': 'left',
      });
      await old.insert('entry_reps', {
        'set_id': setId,
        'number': 1,
        'completed_at_us': 2000000,
      });
      await old.insert('entry_form_events', {
        'set_id': setId,
        'rep_number': 1,
        'position': 0,
        'rule_id': 'rule_$position',
      });
      await old.insert('entry_other_sides', {
        'set_id': setId,
        'side': 'right',
        'done': position == 1 ? 1 : 0,
      });
    }
    await old.insert('exercise_set_levels', {
      'exercise_id': 'split_squat',
      'sets': 2,
      'offer_answered_after': entryId,
    });
    await old.close();

    final store = await open();
    final entry = (await store.exerciseHistory.entries()).single;
    expect(entry.id, entryId);
    expect(entry.finishedAt, _t0.add(_min(5)));
    expect(entry.feelRating, FeelRating.aboutRight);
    expect(
      [for (final s in entry.sets) s.finishedAt],
      [_t0.add(_min(1)), _t0.add(_min(2))],
    );
    expect(
      [for (final s in entry.sets) s.reps.single.flaggedRules],
      [
        ['rule_1'],
        ['rule_2'],
      ],
    );
    expect([for (final s in entry.sets) s.coachedSide], [Side.left, Side.left]);
    expect(
      [for (final s in entry.sets) s.selfReported],
      [
        const SelfReportedSide(side: Side.right, done: true),
        const SelfReportedSide(side: Side.right, done: false),
      ],
    );
    // The lifted cap, on a new entry in the upgraded database.
    final more = await store.exerciseHistory.startEntry(
      _set('wall_slide', _t0),
    );
    for (var i = 1; i < DoseLimits.maxSets; i++) {
      await store.exerciseHistory.addSet(
        more,
        _set('wall_slide', _t0.add(_min(i))),
      );
    }
    expect(
      (await store.exerciseHistory.entries())
          .singleWhere((e) => e.id == more)
          .sets,
      hasLength(DoseLimits.maxSets),
    );
    await store.close();

    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    expect(await db.getVersion(), SqliteUserDataStore.schemaVersion);
    expect({
      for (final t in await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ))
        t['name'],
    }, SqliteUserDataStore.tables.toSet());
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    // The rebuilt children point at the renamed tables, not the _v9 ones.
    final schema =
        (await db.rawQuery(
              "SELECT group_concat(sql, ' ') AS s FROM sqlite_master",
            )).single['s']!
            as String;
    expect(schema, isNot(contains('_v9')));
    // Deleting the old entry still cascades through every child table.
    await db.delete('exercise_entries', where: 'id = ?', whereArgs: [entryId]);
    expect(await count(db, 'entry_sets'), DoseLimits.maxSets);
    expect(await count(db, 'entry_reps'), DoseLimits.maxSets);
    expect(await count(db, 'entry_form_events'), DoseLimits.maxSets);
    expect(await count(db, 'entry_other_sides'), 0);
    await db.close();
  });

  test('a version-9 database is upgraded to 10: the set levels are dropped '
      '(D52, R3); entries, routines and runs are kept', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 9,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final step in SqliteUserDataStore.migrations.take(9)) {
            for (final sql in step) {
              await db.execute(sql);
            }
          }
        },
      ),
    );
    final entryId = await old.insert('exercise_entries', {
      'exercise_id': 'wall_slide',
      'exercise_name': 'Wall slide',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'finished_at_us': _t0.add(_min(5)).microsecondsSinceEpoch,
      'feel_rating': 'tooEasy',
    });
    final setId = await old.insert('entry_sets', {
      'entry_id': entryId,
      'position': 1,
      'exercise_name': 'Wall slide',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'finished_at_us': _t0.add(_min(1)).microsecondsSinceEpoch,
      'is_hold': 0,
      'held_us': 0,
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
      'rule_id': 'uneven_elbow_height',
    });
    await old.insert('exercise_set_levels', {
      'exercise_id': 'wall_slide',
      'sets': 2,
      'offer_answered_after': entryId,
    });
    final routineId = await old.insert('routines', {
      'name': 'Morning',
      'created_at_us': _t0.microsecondsSinceEpoch,
      'updated_at_us': _t0.microsecondsSinceEpoch,
    });
    await old.insert('routine_steps', {
      'routine_id': routineId,
      'position': 0,
      'exercise_id': 'wall_slide',
      'sets': 1,
      'reps': 10,
      'rest_seconds': 30,
    });
    final runId = await old.insert('routine_runs', {
      'routine_id': routineId,
      'routine_name': 'Morning',
      'started_at_us': _t0.microsecondsSinceEpoch,
      'finished_at_us': _t0.add(_min(6)).microsecondsSinceEpoch,
    });
    await old.insert('run_steps', {
      'run_id': runId,
      'position': 0,
      'exercise_id': 'wall_slide',
      'sets': 1,
      'reps': 10,
      'rest_seconds': 30,
      'outcome': 'done',
      'entry_id': entryId,
    });
    await old.close();

    final store = await open();
    final entry = (await store.exerciseHistory.entries()).single;
    expect(entry.id, entryId);
    expect(entry.feelRating, FeelRating.tooEasy);
    expect(entry.sets.single.reps.single.flaggedRules, ['uneven_elbow_height']);
    final routine = (await store.routines.list()).single;
    expect(routine.id, routineId);
    expect(routine.steps.single.dose, Dose(sets: 1, reps: 10, restSeconds: 30));
    final run = (await store.routineRuns.runs()).single;
    expect(run.status, RunStatus.finished);
    expect(
      run.steps.single.outcome,
      StepOutcome(StepResult.done, entryId: entryId),
    );
    expect(run.steps.single.entry?.id, entryId);
    await store.close();

    final db = await databaseFactoryFfi.openDatabase(path);
    expect(await db.getVersion(), SqliteUserDataStore.schemaVersion);
    expect(
      await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE name = 'exercise_set_levels'",
      ),
      isEmpty,
    );
    expect({
      for (final t in await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ))
        t['name'],
    }, SqliteUserDataStore.tables.toSet());
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    await db.close();
  });

  test('the database rejects runs and routines that break the rules', () async {
    final store = await open();
    final entryId = await store.exerciseHistory.startEntry(
      _set('wall_slide', _t0),
    );
    final routineId = await store.routines.save(_routine(), _t0);
    final run = await store.routineRuns.startRun(_routine(), _t0);
    await store.close();
    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    Future<void> rejects(Future<Object?> f) =>
        expectLater(f, throwsA(isA<DatabaseException>()));
    Future<void> step(Map<String, Object?> values) => rejects(
      db.update(
        'run_steps',
        values,
        where: 'run_id = ? AND position = 0',
        whereArgs: [run],
      ),
    );
    await step({'outcome': 'fine'});
    await step({'outcome': 'done', 'entry_id': null});
    await step({'outcome': 'skipped', 'entry_id': entryId});
    await step({'outcome': 'notReached', 'entry_id': entryId});
    await step({'outcome': 'done', 'entry_id': entryId + 99});
    await step({'reps': null});
    await step({'hold_seconds': 30});
    await step({'sets': DoseLimits.maxSets + 1});
    await step({'reps': DoseLimits.maxReps + 1});
    await step({'rest_seconds': 20});
    await rejects(
      db.update(
        'routine_runs',
        {'preset_id': 'upper_back', 'routine_id': routineId},
        where: 'id = ?',
        whereArgs: [run],
      ),
    );
    await rejects(
      db.update(
        'routine_runs',
        {'finished_at_us': _t0.subtract(_min(1)).microsecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [run],
      ),
    );
    await rejects(
      db.update(
        'routines',
        {'name': ''},
        where: 'id = ?',
        whereArgs: [routineId],
      ),
    );
    await rejects(
      db.update(
        'routines',
        {'name': 'x' * (Routine.maxNameLength + 1)},
        where: 'id = ?',
        whereArgs: [routineId],
      ),
    );
    // An entry a run step points at cannot be deleted on its own.
    await db.update(
      'run_steps',
      {'outcome': 'done', 'entry_id': entryId},
      where: 'run_id = ? AND position = 0',
      whereArgs: [run],
    );
    await rejects(
      db.delete('exercise_entries', where: 'id = ?', whereArgs: [entryId]),
    );
    await db.close();
  });

  test('delete all leaves no routine or run rows, and no stored text in the '
      'file', () async {
    final store = await open();
    final id = await store.routines.save(
      Routine(
        name: 'marker_routine_zq',
        steps: [
          RoutineStep(exerciseId: 'marker_exercise_zq', dose: _reps(2, 10)),
        ],
      ),
      _t0,
    );
    final run = await store.routineRuns.startRun(
      (await store.routines.get(id))!,
      _t0,
    );
    final entryId = await store.exerciseHistory.startEntry(
      _set('marker_exercise_zq', _t0),
    );
    await store.routineRuns.recordStep(
      run,
      0,
      StepOutcome(StepResult.done, entryId: entryId),
    );
    await store.routineRuns.finishRun(run, _t0);
    await store.close();
    expect(_fileHas(path, 'marker_routine_zq'), isTrue);

    final reopened = await open();
    await reopened.deleteAll();
    await reopened.close();

    final db = await databaseFactoryFfi.openDatabase(path);
    for (final table in SqliteUserDataStore.tables) {
      expect(await count(db, table), 0, reason: table);
    }
    await db.close();
    for (final marker in ['marker_routine_zq', 'marker_exercise_zq']) {
      expect(_fileHas(path, marker), isFalse, reason: marker);
    }
  });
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
