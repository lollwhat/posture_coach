import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/rest_timer.dart';
import 'coaching_run.dart';
import 'coaching_screen.dart';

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
/// reps or hold time and rest; `perSide` from the catalogue (D29); a rest
/// countdown between sets; saved to History as one entry (HE-1, D43(e)).
/// The routine runner (`RoutineRunScreen`) shows one for each step.
///
/// [onEntryStored] is called with the entry's id once its first set is
/// stored. [onStepOver] is called after the last set's summary, once every
/// save has been tried. [paused] stops the camera and the rest countdown;
/// [onPause] shows Pause on the live step.
class StepRun extends ConsumerStatefulWidget {
  const StepRun({
    super.key,
    required this.args,
    required this.perSide,
    required this.lastSetLabel,
    required this.onStepOver,
    this.onEntryStored,
    this.onSetEnded,
    this.onPause,
    this.paused = false,
    this.isPaused,
  });

  final CoachingRunArgs args;
  final bool perSide;
  final String lastSetLabel;
  final ValueChanged<StepCoachingResult> onStepOver;
  final ValueChanged<int>? onEntryStored;

  /// A set's coached part ended (before it is stored).
  final VoidCallback? onSetEnded;
  final VoidCallback? onPause;
  final bool paused;

  /// Passed to [RestStep.isPaused].
  final ValueGetter<bool>? isPaused;

  @override
  ConsumerState<StepRun> createState() => _StepRunState();
}

class _StepRunState extends ConsumerState<StepRun> {
  /// The step's sets and saves, fixed when the step opens.
  late final CoachingRunArgs _args = widget.args;

  var _leaving = false;

  CoachingRunController get _run =>
      ref.read(coachingRunProvider(_args).notifier);

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    final result = await _run.finish();
    if (mounted) widget.onStepOver(result);
  }

  Future<void> _setEnded(ExerciseSummary summary, Side? coachedSide) async {
    final run = _run;
    widget.onSetEnded?.call();
    await run.setEnded(summary, coachedSide: coachedSide);
    if (run.entryId case final id? when mounted) {
      widget.onEntryStored?.call(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = ref.watch(coachingRunProvider(_args));
    final dose = _args.dose;
    if (run.resting) {
      return RestStep(
        title: _args.exerciseName,
        nextSet: run.setNumber + 1,
        totalSets: run.totalSets,
        seconds: dose.restSeconds,
        paused: widget.paused,
        isPaused: widget.isPaused,
        onDone: _run.endRest,
      );
    }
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
      saveFailed: run.saveFailed,
      lastSetLabel: widget.lastSetLabel,
      onPause: widget.onPause,
      paused: widget.paused,
      onSetStarted: _run.setStarted,
      onSetEnded: (summary, coachedSide) =>
          unawaited(_setEnded(summary, coachedSide)),
      onSecondSideEnded: (summary, side) =>
          unawaited(_run.secondSideEnded(summary, side)),
      onOtherSide: _run.otherSide,
      onFinished: (_, _) {
        if (run.isLastSet) {
          unawaited(_leave());
        } else {
          _run.startRest();
        }
      },
    );
  }
}

/// The rest between sets (M9): a countdown from [seconds], then [onDone].
/// Start now ends it early (developer's decision, 6 Dec). The camera is off
/// (developer's decision, 6 Dec): the last set's screen has closed, and the
/// next set turns it on again and runs the framing check.
///
/// The countdown counts ticks of one second, so it waits while the app is
/// suspended, and while [paused] (R3). Start now takes no taps for [RestStep.tapGuard] after the
/// step opens: it sits where the summary's button was, so a quick second
/// tap there must not skip the rest.
class RestStep extends StatefulWidget {
  const RestStep({
    super.key,
    required this.title,
    required this.nextSet,
    required this.totalSets,
    required this.seconds,
    required this.onDone,
    this.paused = false,
    this.isPaused,
  });

  final String title;
  final int nextSet;
  final int totalSets;
  final int seconds;
  final VoidCallback onDone;
  final bool paused;

  /// Reads whether the run is paused now. The countdown asks it on each
  /// tick, so it stops even while the app is hidden and draws no frames
  /// (the [paused] flag only arrives with the next build).
  final ValueGetter<bool>? isPaused;

  /// How long Start now ignores taps after the step opens.
  static const tapGuard = Duration(milliseconds: 600);

  @override
  State<RestStep> createState() => _RestStepState();
}

class _RestStepState extends State<RestStep> {
  late int _left = widget.seconds;
  Timer? _timer;
  var _done = false;
  late final Timer _guard;
  var _guarded = true;

  bool get _paused => widget.paused || (widget.isPaused?.call() ?? false);

  @override
  void initState() {
    super.initState();
    _guard = Timer(RestStep.tapGuard, () => _guarded = false);
    if (_left <= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _end());
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _paused) return;
        setState(() => _left--);
        if (_left <= 0) _end();
      });
    }
  }

  void _end() {
    if (_done || !mounted) return;
    _done = true;
    _timer?.cancel();
    widget.onDone();
  }

  void _startNow() {
    if (_guarded || _paused) return;
    _end();
  }

  @override
  void dispose() {
    _guard.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scrollActions = actionsScrollWithContent(context);
    final start = PrimaryButton(
      key: const Key('rest-start-now'),
      label: 'Start now',
      onPressed: _startNow,
    );
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(widget.title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  children: [
                    ScreenHeading('Rest', style: text.headlineMedium),
                    const SizedBox(height: Spacing.s),
                    Text(
                      'Set ${widget.nextSet} of ${widget.totalSets} starts '
                      'when the timer ends. The camera is off while you rest.',
                      style: text.bodyLarge,
                    ),
                    const SizedBox(height: Spacing.xl),
                    Center(
                      child: RestTimer(
                        remaining: Duration(seconds: _left),
                        total: Duration(seconds: widget.seconds),
                      ),
                    ),
                    if (scrollActions) ...[
                      const SizedBox(height: Spacing.xl),
                      start,
                    ],
                  ],
                ),
              ),
              if (!scrollActions) ...[const SizedBox(height: Spacing.l), start],
            ],
          ),
        ),
      ),
    );
  }
}
