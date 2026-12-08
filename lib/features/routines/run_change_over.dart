import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/rest_timer.dart';
import '../exercise/dose_text.dart';
import '../exercise/exercise_figure.dart';
import 'run_controller.dart';
import 'run_text.dart';

/// The change-over before a routine step (R3, mockup `ChangeOver.html`):
/// "Exercise n of N" with progress segments and End routine; "Up next"
/// with the exercise, its dose and its figure inside the rest ring; the
/// turn card when the camera view changes, and the "Then …" line; Skip
/// and Start now.
///
/// The ring counts down the step's own rest (D52); before the first step,
/// or with no rest, there is no countdown and Start now starts it. When
/// the countdown ends, [onStart] opens the step's setup. The countdown
/// waits while [paused] and while the app is suspended (ticks of one
/// second).
///
/// Skip and Start now take no taps for [tapGuard] after the screen opens:
/// they sit where the set summary's button was.
class ChangeOverView extends StatefulWidget {
  const ChangeOverView({
    super.key,
    required this.request,
    required this.step,
    required this.turn,
    required this.onStart,
    required this.onSkip,
    required this.onEnd,
    this.paused = false,
    this.isPaused,
  });

  final RoutineRunRequest request;
  final int step;

  /// The camera view changes before this step: show the turn card.
  final bool turn;
  final VoidCallback onStart;
  final VoidCallback onSkip;
  final VoidCallback onEnd;
  final bool paused;

  /// Reads whether the run is paused now. The countdown asks it on each
  /// tick, so it stops even while the app is hidden and draws no frames
  /// (the [paused] flag only arrives with the next build).
  final ValueGetter<bool>? isPaused;

  static const tapGuard = Duration(milliseconds: 600);

  @override
  State<ChangeOverView> createState() => _ChangeOverViewState();
}

class _ChangeOverViewState extends State<ChangeOverView> {
  late final int _rest = widget.step == 0
      ? 0
      : widget.request.routine.steps[widget.step].dose.restSeconds;
  late int _left = _rest;
  Timer? _timer;
  late final Timer _guard;
  var _guarded = true;
  var _done = false;

  bool get _paused => widget.paused || (widget.isPaused?.call() ?? false);

  @override
  void initState() {
    super.initState();
    _guard = Timer(ChangeOverView.tapGuard, () => _guarded = false);
    if (_rest > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _paused) return;
        setState(() => _left--);
        if (_left <= 0) _start();
      });
    }
  }

  void _start() {
    if (_done || !mounted) return;
    _done = true;
    _timer?.cancel();
    widget.onStart();
  }

  void _tapStart() {
    if (_guarded || _paused) return;
    _start();
  }

  void _tapSkip() {
    if (_guarded || _paused || _done) return;
    _done = true;
    _timer?.cancel();
    widget.onSkip();
  }

  @override
  void dispose() {
    _guard.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = CoachColors.of(context);
    final serif = SerifText.of(context);
    final request = widget.request;
    final routine = request.routine;
    final step = widget.step;
    final exercise = request.exercises[step];
    final dose = routine.steps[step].dose;
    final perSide = exercise.catalogue.dosage.perSide;
    final names = [for (final e in request.exercises) e.catalogue.name];
    final then = thenText(names, step);
    final scrollActions = actionsScrollWithContent(context);
    final muted = text.bodyMedium?.copyWith(color: colors.muted);

    final actions = Row(
      children: [
        Expanded(
          child: SecondaryButton(
            key: const Key('change-over-skip'),
            label: 'Skip',
            onPressed: _tapSkip,
          ),
        ),
        const SizedBox(width: Spacing.m),
        Expanded(
          flex: 2,
          child: PrimaryButton(
            key: const Key('change-over-start'),
            label: 'Start now',
            onPressed: _tapStart,
          ),
        ),
      ],
    );

    final where = [
      Text(routine.name, style: muted),
      Text(
        exerciseOfText(step, routine.steps.length),
        key: const Key('change-over-position'),
        style: text.titleMedium,
      ),
    ];
    final end = TextButton(
      key: const Key('change-over-end'),
      onPressed: widget.onEnd,
      child: const Text('End routine'),
    );
    final head = <Widget>[
      // At large text End routine goes under the name, so neither is cut.
      if (scrollActions) ...[
        ...where,
        Align(alignment: AlignmentDirectional.centerEnd, child: end),
      ] else
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: where,
              ),
            ),
            end,
          ],
        ),
      const SizedBox(height: Spacing.s),
      ExcludeSemantics(
        child: _Segments(total: routine.steps.length, current: step),
      ),
      const SizedBox(height: Spacing.l),
    ];
    final body = <Widget>[
      Text('Up next', style: muted),
      ScreenHeading(
        exercise.catalogue.name,
        key: const Key('change-over-name'),
        style: serif.nameLarge,
      ),
      Semantics(
        label: doseSpokenText(dose, perSide: perSide, withRest: true),
        child: ExcludeSemantics(
          child: Text(
            doseText(dose, perSide: perSide, withRest: true),
            style: text.bodyLarge,
          ),
        ),
      ),
      const SizedBox(height: Spacing.l),
      Center(
        child: _RestRing(
          exercise: exercise.exercise,
          left: _left,
          total: _rest,
        ),
      ),
      if (_rest > 0) ...[
        const SizedBox(height: Spacing.s),
        Center(
          child: Text(
            restLeftText(restClock(Duration(seconds: _left))),
            key: const Key('change-over-rest'),
            style: text.titleMedium,
          ),
        ),
      ],
      if (widget.turn) ...[
        const SizedBox(height: Spacing.l),
        _TurnCard(exercise: exercise.exercise),
      ],
      if (then != null) ...[
        const SizedBox(height: Spacing.m),
        Text(then, key: const Key('change-over-then'), style: muted),
      ],
    ];

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.screen,
            Spacing.m,
            Spacing.screen,
            Spacing.l,
          ),
          // At large text the whole screen scrolls, header included, so
          // nothing is squeezed out of view.
          child: scrollActions
              ? ListView(
                  children: [
                    ...head,
                    ...body,
                    const SizedBox(height: Spacing.l),
                    actions,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...head,
                    Expanded(child: ListView(children: body)),
                    const SizedBox(height: Spacing.m),
                    actions,
                  ],
                ),
        ),
      ),
    );
  }
}

/// One segment per step: steps before [current] in ink, [current] in the
/// accent, later ones as a line.
class _Segments extends StatelessWidget {
  const _Segments({required this.total, required this.current});

  final int total;
  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: Spacing.xs),
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: i < current
                    ? ink
                    : i == current
                    ? colors.accent
                    : colors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The exercise's figure inside the rest ring. The ring empties as the
/// rest runs out; with no countdown it is a plain track.
class _RestRing extends StatelessWidget {
  const _RestRing({
    required this.exercise,
    required this.left,
    required this.total,
  });

  final ExerciseDefinition exercise;
  final int left;
  final int total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = CoachColors.of(context);
    return Semantics(
      key: const Key('change-over-ring'),
      container: true,
      label: total > 0
          ? 'Rest timer, ${restClock(Duration(seconds: left))} left'
          : null,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: total > 0 ? (left / total).clamp(0.0, 1.0) : 0,
                  strokeWidth: 6,
                  color: scheme.primary,
                  backgroundColor: colors.line,
                ),
              ),
              ExerciseFigure(exercise: exercise, size: 120),
            ],
          ),
        ),
      ),
    );
  }
}

/// How to turn for the next exercise, when the camera view changes.
class _TurnCard extends StatelessWidget {
  const _TurnCard({required this.exercise});

  final ExerciseDefinition exercise;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = CoachColors.of(context);
    return Container(
      key: const Key('change-over-turn'),
      padding: const EdgeInsets.all(Spacing.l),
      decoration: BoxDecoration(
        color: colors.accentTint,
        borderRadius: BorderRadius.circular(Radii.tile),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(Icons.switch_left, color: colors.accent),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(turnText(exercise), style: text.titleMedium),
                Text(turnHintText, style: text.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
