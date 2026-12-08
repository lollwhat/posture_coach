import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/rest_timer.dart';
import '../exercise/set_offer.dart';
import '../history/history_providers.dart';
import 'coaching_run.dart';
import 'coaching_screen.dart';

/// One run of an exercise (M9) at [dose] (RO-1, D52): its sets, reps or
/// hold time and rest come from the dose the user set on the exercise
/// screen, `perSide` from the catalogue (D29); a rest countdown between
/// sets, and saving to History as one entry (HE-1, D43(e)). The stored set
/// level (D30) no longer decides the sets (D52); R3 replaces this screen
/// with its routine runner.
///
/// [onLeave] is called after the final summary, once every save has been
/// tried, with whether all of them worked. The router returns to the
/// exercise screen (developer's decision, 6 Dec).
class CoachingRunScreen extends StatelessWidget {
  const CoachingRunScreen({
    super.key,
    required this.catalogue,
    required this.dose,
    required this.onLeave,
  });

  final CatalogueExercise catalogue;
  final Dose dose;

  final void Function({required bool saved}) onLeave;

  @override
  Widget build(BuildContext context) => _Run(
    args: (
      exerciseId: catalogue.id,
      exerciseName: catalogue.name,
      totalSets: dose.sets,
    ),
    dose: dose,
    perSide: catalogue.dosage.perSide,
    onLeave: onLeave,
  );
}

class _Run extends ConsumerStatefulWidget {
  const _Run({
    required this.args,
    required this.dose,
    required this.perSide,
    required this.onLeave,
  });

  final CoachingRunArgs args;
  final Dose dose;
  final bool perSide;
  final void Function({required bool saved}) onLeave;

  @override
  ConsumerState<_Run> createState() => _RunState();
}

class _RunState extends ConsumerState<_Run> {
  /// The run's sets and saves, fixed when the run opens.
  late final CoachingRunArgs _args = widget.args;

  var _leaving = false;

  CoachingRunController get _run =>
      ref.read(coachingRunProvider(_args).notifier);

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    var saved = false;
    try {
      saved = await _run.finish();
    } finally {
      // Always leave: a save that went wrong must not keep the user here.
      if (mounted) {
        final id = _args.exerciseId;
        // The finished, rated entry may earn a set offer for the next run.
        ref
          ..invalidate(exerciseSetOfferProvider(id))
          ..invalidate(exerciseEntriesProvider);
        widget.onLeave(saved: saved);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = ref.watch(coachingRunProvider(_args));
    if (run.resting) {
      return RestStep(
        title: _args.exerciseName,
        nextSet: run.setNumber + 1,
        totalSets: run.totalSets,
        seconds: widget.dose.restSeconds,
        onDone: _run.endRest,
      );
    }
    final dose = widget.dose;
    return CoachingScreen(
      // A new screen, controller and camera source for each set.
      key: ValueKey('set-${run.setNumber}'),
      exerciseId: _args.exerciseId,
      targetReps: dose.reps,
      targetHoldSeconds: dose.holdSeconds,
      perSide: widget.perSide,
      setNumber: run.setNumber,
      totalSets: run.totalSets,
      rating: run.rating,
      onRate: _run.rate,
      saveFailed: run.saveFailed,
      onSetStarted: _run.setStarted,
      onSetEnded: (summary, coachedSide) =>
          _run.setEnded(summary, coachedSide: coachedSide),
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
/// suspended. Start now takes no taps for [RestStep.tapGuard] after the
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
  });

  final String title;
  final int nextSet;
  final int totalSets;
  final int seconds;
  final VoidCallback onDone;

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

  @override
  void initState() {
    super.initState();
    _guard = Timer(RestStep.tapGuard, () => _guarded = false);
    if (_left <= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _end());
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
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
    if (_guarded) return;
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
