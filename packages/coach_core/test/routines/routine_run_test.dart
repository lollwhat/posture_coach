import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'run_support.dart';

RoutineRun _run(int steps, List<RunEvent> events) =>
    events.fold(RoutineRun(routineOf(steps)), (r, e) => r.on(e));

const _start = StartStep();
const _skip = SkipStep();
const _pause = PauseRun();
const _resume = ResumeRun();
StepDone _done(int id) => StepDone(entryId: id, complete: true);
StepDone _partly(int id) => StepDone(entryId: id, complete: false);

StepOutcome _o(StepResult r, [int? id]) => StepOutcome(r, entryId: id);

/// Every event, for checking which ones a state ignores.
List<RunEvent> _allEvents() => [
  _start,
  _done(9),
  _partly(9),
  _skip,
  _pause,
  _resume,
  EndEarly(),
  EndEarly(entryId: 9),
];

/// The routine run state machine (D51, RO-4).
void main() {
  group('start', () {
    test('a run opens at the first step\'s change-over, nothing decided', () {
      final run = RoutineRun(routineOf(2));
      expect(run.state, const ChangeOver(0));
      expect(run.outcomes, [null, null]);
      expect(run.isOver, isFalse);
    });

    test('a one-step routine also opens with a change-over', () {
      expect(RoutineRun(routineOf(1)).state, const ChangeOver(0));
    });
  });

  group('from a change-over', () {
    test('start step → exercising the same step', () {
      expect(_run(2, [_start]).state, const Exercising(0));
    });

    test('skip → skipped, on to the next change-over', () {
      final run = _run(2, [_skip]);
      expect(run.state, const ChangeOver(1));
      expect(run.outcomes, [_o(StepResult.skipped), null]);
    });

    test('skip on the last step → finished', () {
      final run = _run(2, [_skip, _skip]);
      expect(run.state, const RunFinished());
      expect(run.outcomes, [_o(StepResult.skipped), _o(StepResult.skipped)]);
      expect(run.isOver, isTrue);
    });

    test('pause → paused from the change-over', () {
      expect(_run(2, [_pause]).state, const Paused(ChangeOver(0)));
    });

    test('end early → ended early, this and later steps not reached', () {
      final run = _run(3, [_start, _done(1), EndEarly()]);
      expect(run.state, const RunEndedEarly());
      expect(run.outcomes, [
        _o(StepResult.done, 1),
        _o(StepResult.notReached),
        _o(StepResult.notReached),
      ]);
    });

    test('ignores step done and resume', () {
      for (final e in [_done(9), _partly(9), _resume]) {
        final before = _run(2, []);
        expect(identical(before.on(e), before), isTrue, reason: '$e');
      }
    });

    test('end early with an entry throws: a change-over has none (runner '
        'bug, developer\'s decision 8 Dec)', () {
      expect(() => _run(2, []).on(EndEarly(entryId: 9)), throwsStateError);
      expect(
        () => _run(3, [_start, _done(1)]).on(EndEarly(entryId: 1)),
        throwsStateError,
      );
    });
  });

  group('while exercising', () {
    test('step done, complete → done with its entry, next change-over', () {
      final run = _run(2, [_start, _done(4)]);
      expect(run.state, const ChangeOver(1));
      expect(run.outcomes, [_o(StepResult.done, 4), null]);
    });

    test('step done, not complete → partly done with its entry', () {
      final run = _run(2, [_start, _partly(4)]);
      expect(run.state, const ChangeOver(1));
      expect(run.outcomes, [_o(StepResult.partlyDone, 4), null]);
    });

    test('step done on the last step → finished', () {
      final run = _run(2, [_start, _done(4), _start, _partly(5)]);
      expect(run.state, const RunFinished());
      expect(run.outcomes, [
        _o(StepResult.done, 4),
        _o(StepResult.partlyDone, 5),
      ]);
    });

    test('a one-step routine finishes after its step', () {
      final run = _run(1, [_start, _done(4)]);
      expect(run.state, const RunFinished());
      expect(run.outcomes, [_o(StepResult.done, 4)]);
    });

    test('skip → skipped with no entry, next change-over', () {
      final run = _run(2, [_start, _skip]);
      expect(run.state, const ChangeOver(1));
      expect(run.outcomes, [_o(StepResult.skipped), null]);
    });

    test('pause → paused from exercising', () {
      expect(_run(2, [_start, _pause]).state, const Paused(Exercising(0)));
    });

    test('end early with an entry → partly done, later steps not reached', () {
      final run = _run(3, [_start, EndEarly(entryId: 6)]);
      expect(run.state, const RunEndedEarly());
      expect(run.outcomes, [
        _o(StepResult.partlyDone, 6),
        _o(StepResult.notReached),
        _o(StepResult.notReached),
      ]);
    });

    test('end early before any set was stored → partly done, no entry', () {
      final run = _run(1, [_start, EndEarly()]);
      expect(run.outcomes, [_o(StepResult.partlyDone)]);
    });

    test('ignores start step and resume', () {
      for (final e in [_start, _resume]) {
        final before = _run(2, [_start]);
        expect(identical(before.on(e), before), isTrue, reason: '$e');
      }
    });
  });

  group('while paused', () {
    test('resume returns to the change-over or exercising it came from', () {
      expect(_run(2, [_pause, _resume]).state, const ChangeOver(0));
      expect(_run(2, [_start, _pause, _resume]).state, const Exercising(0));
    });

    test('end early from a paused change-over → step not reached', () {
      final run = _run(2, [_pause, EndEarly()]);
      expect(run.state, const RunEndedEarly());
      expect(run.outcomes, [
        _o(StepResult.notReached),
        _o(StepResult.notReached),
      ]);
    });

    test('end early from paused exercising → partly done', () {
      final run = _run(2, [_start, _pause, EndEarly(entryId: 3)]);
      expect(run.state, const RunEndedEarly());
      expect(run.outcomes, [
        _o(StepResult.partlyDone, 3),
        _o(StepResult.notReached),
      ]);
    });

    test('ignores start, step done, skip and pause', () {
      for (final events in [
        [_pause],
        [_start, _pause],
      ]) {
        final before = _run(2, events);
        for (final e in [_start, _done(9), _partly(9), _skip, _pause]) {
          expect(identical(before.on(e), before), isTrue, reason: '$e');
        }
      }
    });

    test('end early with an entry from a paused change-over throws', () {
      expect(
        () => _run(2, [_pause]).on(EndEarly(entryId: 9)),
        throwsStateError,
      );
    });
  });

  group('once over', () {
    test('finished and ended early ignore every event', () {
      for (final over in [
        _run(1, [_skip]),
        _run(2, [EndEarly()]),
      ]) {
        expect(over.isOver, isTrue);
        for (final e in _allEvents()) {
          expect(identical(over.on(e), over), isTrue, reason: '$e');
        }
      }
    });
  });

  group('events and outcomes', () {
    test('an entry id must be a stored one', () {
      expect(() => StepDone(entryId: 0, complete: true), throwsArgumentError);
      expect(() => EndEarly(entryId: 0), throwsArgumentError);
    });

    test('a done step needs an entry; skipped and not reached have none', () {
      expect(() => StepOutcome(StepResult.done), throwsArgumentError);
      expect(
        () => StepOutcome(StepResult.skipped, entryId: 1),
        throwsArgumentError,
      );
      expect(
        () => StepOutcome(StepResult.notReached, entryId: 1),
        throwsArgumentError,
      );
      expect(StepOutcome(StepResult.partlyDone).entryId, isNull);
    });

    test('outcomes are unmodifiable', () {
      expect(
        () => _run(1, []).outcomes[0] = _o(StepResult.skipped),
        throwsUnsupportedError,
      );
    });

    test('the earlier run is unchanged by an event (immutable)', () {
      final first = RoutineRun(routineOf(2));
      first.on(_skip);
      expect(first.state, const ChangeOver(0));
      expect(first.outcomes, [null, null]);
    });
  });
}
