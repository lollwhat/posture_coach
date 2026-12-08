import 'dart:math';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'run_support.dart';

/// A random event, with ids that are fresh and stored (above 0). As a
/// runner does, it ends early with an entry only while a step is coached:
/// a change-over has none (EndEarly with one there throws).
RunEvent _randomEvent(Random rnd, RunState state, int Function() nextId) =>
    switch (rnd.nextInt(8)) {
      0 => const StartStep(),
      1 => StepDone(entryId: nextId(), complete: true),
      2 => StepDone(entryId: nextId(), complete: false),
      3 => const SkipStep(),
      4 => const PauseRun(),
      5 => const ResumeRun(),
      // Ending early is rarer, so most runs get through several steps.
      _ =>
        rnd.nextInt(8) == 0
            ? EndEarly(
                entryId:
                    switch (state) {
                      Exercising() ||
                      Paused(previous: Exercising()) => rnd.nextBool(),
                      _ => false,
                    }
                    ? nextId()
                    : null,
              )
            : const StartStep(),
    };

/// Over seeded random event sequences (RO-4): every run ends in
/// [RunFinished] or [RunEndedEarly], every step then has exactly one
/// outcome, skipped and not-reached steps have no entry, and outcomes are
/// decided in step order and never change once set.
void main() {
  test('random event sequences always end, with one outcome per step', () {
    var endedEarly = 0;
    var finished = 0;
    for (var seed = 0; seed < 500; seed++) {
      final rnd = Random(seed);
      var id = 0;
      final steps = 1 + rnd.nextInt(Routine.maxSteps);
      var run = RoutineRun(routineOf(steps));
      var events = 0;
      while (!run.isOver) {
        expect(events, lessThan(10000), reason: 'seed $seed never ended');
        final next = run.on(_randomEvent(rnd, run.state, () => ++id));
        events++;

        // Outcomes already set never change.
        for (var i = 0; i < steps; i++) {
          if (run.outcomes[i] != null) {
            expect(next.outcomes[i], run.outcomes[i], reason: 'seed $seed');
          }
        }
        // While the run goes on, the steps before the current one are
        // decided and the rest are not.
        if (!next.isOver) {
          final current = switch (next.state) {
            ChangeOver(:final step) || Exercising(:final step) => step,
            Paused(previous: ChangeOver(:final step)) => step,
            Paused(previous: Exercising(:final step)) => step,
            _ => throw StateError('${next.state}'),
          };
          for (var i = 0; i < steps; i++) {
            expect(
              next.outcomes[i] != null,
              i < current,
              reason: 'seed $seed, step $i at $current',
            );
          }
        }
        run = next;
      }

      expect(run.state, anyOf(const RunFinished(), const RunEndedEarly()));
      run.state is RunFinished ? finished++ : endedEarly++;
      expect(run.outcomes, hasLength(steps));
      expect(run.outcomes, everyElement(isNotNull), reason: 'seed $seed');
      for (final o in run.outcomes.nonNulls) {
        if (o.result == StepResult.skipped ||
            o.result == StepResult.notReached) {
          expect(o.entryId, isNull, reason: 'seed $seed');
        }
        if (o.result == StepResult.done) {
          expect(o.entryId, isNotNull, reason: 'seed $seed');
        }
      }
      if (run.state is RunFinished) {
        expect(
          run.outcomes.any((o) => o!.result == StepResult.notReached),
          isFalse,
          reason: 'seed $seed',
        );
      }
    }
    // Both endings are reached, so the test covers both.
    expect(finished, greaterThan(50));
    expect(endedEarly, greaterThan(50));
  });
}
