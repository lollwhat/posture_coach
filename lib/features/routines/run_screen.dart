import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/app_dialog.dart';
import '../../app/widgets/app_sheet.dart';
import '../../app/widgets/buttons.dart';
import '../coaching/coaching_controller.dart' show workoutComplete;
import '../coaching/coaching_run_screen.dart';
import '../coaching/coaching_providers.dart';
import 'run_change_over.dart';
import 'run_controller.dart';
import 'run_summary_view.dart';
import '../voice/voice_host.dart';
import '../voice/voice_providers.dart';
import '../voice/voice_switch.dart';

/// Runs a routine, or a single exercise as a one-step routine (R3, D51,
/// RO-1): the change-over before each step, the step's coaching
/// ([StepRun]), the pause sheet, and the routine summary.
///
/// Pause (the live step's Pause, or leaving the app) stops the camera and
/// the countdowns and shows the pause sheet: Resume, Skip this exercise,
/// End routine. In a routine, Back pauses too.
///
/// [onLeave] is called once when the user leaves: after a single
/// exercise's last set summary, or when it is ended; after the routine
/// summary's Done. [saved] says whether every save worked.
class RoutineRunScreen extends ConsumerStatefulWidget {
  const RoutineRunScreen({
    super.key,
    required this.request,
    required this.onLeave,
  });

  final RoutineRunRequest request;
  final void Function({required bool saved}) onLeave;

  @override
  ConsumerState<RoutineRunScreen> createState() => _RoutineRunScreenState();
}

class _RoutineRunScreenState extends ConsumerState<RoutineRunScreen>
    with WidgetsBindingObserver {
  RoutineRunRequest get _request => widget.request;

  RoutineRunController get _controller =>
      ref.read(routineRunProvider(_request).notifier);

  late final Set<int> _turns = viewChanges(
    _request.routine,
    (id) => _request.exercises
        .firstWhere((e) => e.catalogue.id == id)
        .exercise
        .cameraView,
  ).toSet();

  var _left = false;

  // Speech only. Count distinct fully completed sets, independent of saves.
  // Skipped steps, early stops and unconfirmed sides leave a gap.
  final _completed = <(int, int)>{};
  String? _summaryGuidance(int step, int set, bool complete) {
    final steps = _request.routine.steps;
    if (complete) _completed.add((step, set));
    if (step != steps.length - 1 || set != steps.last.dose.sets) return null;
    final planned = steps.fold<int>(0, (n, s) => n + s.dose.sets);
    return _completed.length == planned
        ? workoutComplete
        : 'Check your summary.';
  }

  // FrameGeometry assumes portrait-up (D23, FC-1). Own the lock for the
  // whole route: the previous set can dispose after the next one mounts.
  void _lockPortrait() {
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lockPortrait();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(SystemChrome.setPreferredOrientations(const []));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Leaving the app pauses the run (R3). Not on `inactive` alone: the
    // camera permission request and Control Center make the app inactive
    // without leaving it.
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _controller.pause();
    } else if (state == AppLifecycleState.resumed) {
      _lockPortrait();
    }
  }

  void _leave({required bool saved}) {
    if (_left) return;
    _left = true;
    widget.onLeave(saved: saved);
  }

  // Match the current step so a skipped set cannot warn on the next one.
  int? _pendingStep;

  bool get _hasPendingReps =>
      _pendingStep != null && _pendingStep == _controller.currentStep;

  Future<void> _confirmEnd() async {
    final single = _request.single;
    final confirmed = await showAppDialog(
      context,
      title: single ? 'End this exercise?' : 'End the routine?',
      message: [
        'Saved sets are kept.',
        if (_hasPendingReps) "Reps in this unfinished set won't be saved.",
        if (!single) 'Exercises you haven’t started are marked as not reached.',
      ].join(' '),
      confirmLabel: single ? 'End exercise' : 'End routine',
    );
    if (confirmed && mounted) await _controller.endEarly();
  }

  bool _pausedNow() =>
      ref.read(routineRunProvider(_request)).run.state is Paused;

  /// The step started by "I'm ready" on its change-over (D58): its first
  /// set skips the setup step.
  int? _startLive;

  /// The step after [step] and its rest, counted down on [step]'s last set
  /// summary (D58); `null` on the last step.
  ({String name, int restSeconds})? _nextUp(int step) {
    final next = step + 1;
    if (next >= _request.routine.steps.length) return null;
    return (
      name: _request.exercises[next].catalogue.name,
      restSeconds: _request.routine.steps[next].dose.restSeconds,
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(routineRunProvider(_request));
    final run = view.run;
    final paused = run.state is Paused;
    final shown = switch (run.state) {
      Paused(:final previous) => previous,
      final s => s,
    };
    if (run.isOver) {
      if (_request.single) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _leave(saved: !view.saveFailed),
        );
        return const Scaffold();
      }
      final summary = view.summary;
      if (summary == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return RoutineSummaryView(
        request: _request,
        summary: summary,
        finishedAt: view.finishedAt ?? DateTime.now(),
        endedEarly: run.state is RunEndedEarly,
        saveFailed: view.saveFailed,
        onDone: () => _leave(saved: !view.saveFailed),
      );
    }
    final body = switch (shown) {
      ChangeOver(:final step) => ChangeOverView(
        key: ValueKey('change-over-$step'),
        request: _request,
        step: step,
        turn: _turns.contains(step),
        paused: paused,
        isPaused: _pausedNow,
        onStart: _controller.startStep,
        onReady: () {
          // "I'm ready" here means the phone is propped: coach at once
          // (D58).
          _startLive = step;
          _controller.startStep();
        },
        onSkip: () => unawaited(_controller.skip()),
        onEnd: () => unawaited(_confirmEnd()),
      ),
      Exercising(:final step) => StepRun(
        key: ValueKey('step-$step'),
        args: _controller.stepArgs(step),
        perSide: _request.exercises[step].catalogue.dosage.perSide,
        lastSetLabel: _request.single
            ? 'Done'
            : step == _request.routine.steps.length - 1
            ? 'See summary'
            : 'Next exercise',
        paused: paused,
        isPaused: _pausedNow,
        onPause: _controller.pause,
        onPendingRepsChanged: (pending) =>
            setState(() => _pendingStep = pending ? step : null),
        onSetEnded: _controller.setEnded,
        onStepOver: _controller.stepOver,
        nextUp: _nextUp(step),
        summaryGuidance: heartGuidance
            ? (set, complete) => _summaryGuidance(step, set, complete)
            : null,
        startLive: _startLive == step,
      ),
      _ => const SizedBox.shrink(),
    };
    final voiceAvailable = ref.watch(voiceListenerProvider) != null;
    final voiceOn = ref.watch(voiceCommandsOnProvider);
    // Standalone Back keeps its usual behaviour before the first rep,
    // during rest and on summaries. Protect only an unfinished count.
    final pending = _hasPendingReps;
    final pauseOnBack = !_request.single || pending;
    return PopScope(
      canPop: !pauseOnBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && pauseOnBack) _controller.pause();
      },
      child: VoiceCommandHost(
        active: !run.isOver,
        isPaused: _pausedNow,
        onPause: _controller.pause,
        onResume: _controller.resume,
        child: Stack(
          fit: StackFit.expand,
          children: [
            body,
            if (paused) ...[
              ModalBarrier(
                // A tap on the scrim must not pop the route behind the sheet.
                dismissible: false,
                color: CoachColors.of(context).scrim,
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: _PauseSheet(
                  single: _request.single,
                  pending: pending,
                  stepHasSets: view.stepHasSets,
                  lastStep: switch (shown) {
                    ChangeOver(:final step) || Exercising(:final step) =>
                      step == _request.routine.steps.length - 1,
                    _ => true,
                  },
                  onResume: _controller.resume,
                  onSkip: () => unawaited(_controller.skip()),
                  onEnd: () => unawaited(_confirmEnd()),
                  voice: voiceAvailable ? voiceOn : null,
                  onVoice: (on) => unawaited(
                    ref.read(voiceCommandsProvider.notifier).choose(on),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The pause sheet (R3): Resume, Skip this exercise, End routine. The
/// camera is off while it shows.
///
/// Once a set of the step has ended the step cannot be skipped (R1): the
/// second action moves on with what was done ("Next exercise", or "Finish
/// routine" on the last step). A single exercise only offers to end it.
class _PauseSheet extends StatelessWidget {
  const _PauseSheet({
    required this.single,
    required this.pending,
    required this.stepHasSets,
    required this.lastStep,
    required this.onResume,
    required this.onSkip,
    required this.onEnd,
    this.voice,
    this.onVoice,
  });

  /// Whether voice commands are on (D58); `null` hides the switch, where
  /// this build has none.
  final bool? voice;
  final ValueChanged<bool>? onVoice;

  final bool single;
  final bool pending;
  final bool stepHasSets;
  final bool lastStep;
  final VoidCallback onResume;
  final VoidCallback onSkip;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final skipLabel = !stepHasSets
        ? 'Skip this exercise'
        : lastStep
        ? 'Finish routine'
        : 'Next exercise';
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: AppSheet(
        key: const Key('pause-sheet'),
        title: 'Paused',
        subtitle: pending
            ? "The camera is off. If you leave this set now, its reps won't be saved."
            : 'The camera is off.',
        primaryLabel: 'Resume',
        onPrimary: onResume,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!single) ...[
              SecondaryButton(
                key: const Key('pause-skip'),
                label: skipLabel,
                onPressed: onSkip,
              ),
              const SizedBox(height: Spacing.s),
            ],
            SecondaryButton(
              key: const Key('pause-end'),
              label: single ? 'End exercise' : 'End routine',
              onPressed: onEnd,
            ),
            if (voice case final on?) ...[
              const SizedBox(height: Spacing.s),
              SwitchListTile(
                key: const Key('pause-voice'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Voice commands'),
                subtitle: const Text(voiceCommandsHint),
                value: on,
                onChanged: onVoice,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
