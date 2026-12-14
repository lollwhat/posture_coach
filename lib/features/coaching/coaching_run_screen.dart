import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'coaching_run.dart';
import 'coaching_screen.dart';
import 'set_comparison.dart';

/// The [CoachingRunArgs] of step [step] of a routine run [runKey]: the
/// step's exercise at its dose (D52), with its coaching data ([exercise])
/// for the sides it coaches (R6).
CoachingRunArgs coachingRunArgs(
  CatalogueExercise catalogue,
  ExerciseDefinition exercise,
  Dose dose, {
  required Object runKey,
  required int step,
}) => (
  exerciseId: catalogue.id,
  exerciseName: catalogue.name,
  dose: dose,
  perSide: catalogue.dosage.perSide,
  exercise: exercise,
  runKey: runKey,
  step: step,
);

/// The coaching of one routine step (M9, R3) at its dose (D52): its sets,
/// reps or hold time and rest; `perSide` from the catalogue (D29); saved to
/// History as one entry (HE-1, D43(e)). The routine runner
/// (`RoutineRunScreen`) shows one for each step.
///
/// The rest between sets runs on the set's summary as soon as it shows
/// (D58): when it ends the next set starts, its camera on and its framing
/// check first. With [nextUp], the last set's summary counts down the next
/// exercise's rest the same way, then [onStepOver] moves the routine on to
/// that exercise's change-over.
///
/// [onSetEnded] receives the pending save so the run can retain the entry
/// even if the user leaves before it completes. [onStepOver] is called
/// after the last set's summary, once every save has been tried.
/// [paused] stops the camera and the countdowns;
/// [onPause] shows Pause on the live step. With [startLive], the first set
/// skips its setup step and starts at once ("I'm ready" on the change-over,
/// D58), unless the camera note must show first.
class StepRun extends ConsumerStatefulWidget {
  const StepRun({
    super.key,
    required this.args,
    required this.perSide,
    required this.lastSetLabel,
    required this.onStepOver,
    this.onSetEnded,
    this.onPendingRepsChanged,
    this.onPause,
    this.paused = false,
    this.isPaused,
    this.nextUp,
    this.summaryGuidance,
    this.startLive = false,
  });

  final CoachingRunArgs args;
  final bool perSide;
  final String lastSetLabel;

  final ValueChanged<StepCoachingResult> onStepOver;

  /// The next exercise of the routine and its rest (D52), counted down on
  /// the last set's summary; `null` on the last step or a single exercise.
  final ({String name, int restSeconds})? nextUp;

  final String? Function(int set, bool complete)? summaryGuidance;
  final bool startLive;

  /// A set's coached part ended. The future resolves to the step's stored
  /// entry id, if there is one.
  final ValueChanged<Future<int?>>? onSetEnded;
  final ValueChanged<bool>? onPendingRepsChanged;
  final VoidCallback? onPause;
  final bool paused;

  /// Reads whether the run is paused now, for the countdowns: asked on each
  /// tick, so they stop even while the app is hidden and draws no frames.
  final ValueGetter<bool>? isPaused;

  @override
  ConsumerState<StepRun> createState() => _StepRunState();
}

class _StepRunState extends ConsumerState<StepRun> {
  /// The step's sets and saves, fixed when the step opens.
  late final CoachingRunArgs _args = widget.args;

  var _leaving = false;

  /// Kept only for the next summary in this exercise step.
  TrackedSet? _previousSet;

  CoachingRunController get _run =>
      ref.read(coachingRunProvider(_args).notifier);

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    final result = await _run.finish();
    if (mounted) widget.onStepOver(result);
  }

  void _setEnded(ExerciseSummary summary, Side? coachedSide) {
    final run = _run;
    final saved = run.setEnded(summary, coachedSide: coachedSide);
    widget.onSetEnded?.call(saved.then((_) => run.entryId));
  }

  @override
  Widget build(BuildContext context) {
    final run = ref.watch(coachingRunProvider(_args));
    final dose = _args.dose;
    final next = widget.nextUp;
    final rest = run.isLastSet
        ? (next == null || next.restSeconds <= 0
              ? null
              : SummaryRest(
                  seconds: next.restSeconds,
                  text: (clock) => 'Next: ${next.name}, in $clock',
                ))
        : dose.restSeconds <= 0
        ? null
        : SummaryRest(
            seconds: dose.restSeconds,
            text: (clock) =>
                'Set ${run.setNumber + 1} of ${run.totalSets} starts in $clock',
          );
    return CoachingScreen(
      // A new screen, controller and camera source for each set.
      key: ValueKey('set-${run.setNumber}'),
      exerciseId: _args.exerciseId,
      targetReps: dose.reps,
      targetHoldSeconds: dose.holdSeconds,
      perSide: widget.perSide,
      setNumber: run.setNumber,
      totalSets: run.totalSets,
      runKey: (_args.runKey, _args.step),
      summaryGuidance: (complete) =>
          widget.summaryGuidance?.call(run.setNumber, complete),
      saveFailed: run.saveFailed,
      lastSetLabel: widget.lastSetLabel,
      onPendingRepsChanged: widget.onPendingRepsChanged,
      onPause: widget.onPause,
      paused: widget.paused,
      isPaused: widget.isPaused,
      rest: rest,
      startLive: widget.startLive && run.setNumber == 1,
      onSetStarted: _run.setStarted,
      onSetEnded: _setEnded,
      onSecondSideEnded: (summary, side) =>
          unawaited(_run.secondSideEnded(summary, side)),
      onOtherSide: _run.otherSide,
      previousSet: _previousSet,
      onNextSet: run.isLastSet
          ? null
          : (tracked) {
              if (ref.read(coachingRunProvider(_args)).setNumber !=
                  run.setNumber) {
                return;
              }
              _previousSet = tracked;
              _run.nextSet();
            },
      onFinished: (_, _) => unawaited(_leave()),
    );
  }
}
