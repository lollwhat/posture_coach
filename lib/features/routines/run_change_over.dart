import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/speech/speaker.dart';
import '../coaching/coaching_providers.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/movement_frame.dart';
import '../exercise/dose_text.dart';
import '../exercise/exercise_figure.dart';
import '../voice/voice_targets.dart';
import 'run_controller.dart';
import 'run_text.dart';

/// The change-over before a routine step (R3, mockup `ChangeOver.html`):
/// "Exercise n of N" with progress segments and End routine; "Up next"
/// with the exercise, its dose, positioning and its figure inside a ring;
/// the "Then …" line; Skip and Start now.
///
/// It has no countdown (D58): the rest before a step runs on the last set
/// summary of the step before, so by the time this shows the rest is over.
/// Start now opens the step's setup ([onStart]); "I'm ready" starts the
/// step with no setup step ([onReady]), since the phone is propped.
///
/// Skip and Start now take no taps for [tapGuard] after the screen opens:
/// they sit where the set summary's button was.
class ChangeOverView extends ConsumerStatefulWidget {
  const ChangeOverView({
    super.key,
    required this.request,
    required this.step,
    required this.turn,
    required this.onStart,
    required this.onSkip,
    required this.onEnd,
    this.onReady,
    this.paused = false,
    this.isPaused,
  });

  /// "I'm ready" (D58): the phone is propped, so the step starts with no
  /// setup step. Defaults to [onStart].
  final VoidCallback? onReady;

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
  ConsumerState<ChangeOverView> createState() => _ChangeOverViewState();
}

class _ChangeOverViewState extends ConsumerState<ChangeOverView> {
  Speaker? _transition;

  void _stopTransition() {
    unawaited(_transition?.dispose());
    _transition = null;
  }

  @override
  void didUpdateWidget(ChangeOverView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paused) _stopTransition();
  }

  late final Timer _guard;
  var _guarded = true;
  var _done = false;

  bool get _paused => widget.paused || (widget.isPaused?.call() ?? false);

  @override
  void initState() {
    super.initState();
    if (heartGuidance && widget.step > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            _done ||
            _paused ||
            !(ModalRoute.of(context)?.isCurrent ?? true)) {
          return;
        }
        final exercise = widget.request.exercises[widget.step];
        final sides = SetSides.of(
          exercise.exercise,
          perSide: exercise.catalogue.dosage.perSide,
        );
        final line = switch ((
          exercise.exercise.id,
          exercise.exercise.cameraView,
          sides.first,
        )) {
          ('wall_slide', CameraView.front, _) =>
            'Next up, wall slides. Face the phone.',
          ('split_squat', CameraView.side, Side.left) =>
            'Next up, split squats. Turn so your left side faces the phone.',
          _ => null,
        };
        if (line == null) return;
        final speaker = _transition = ref.read(speakerFactoryProvider)();
        unawaited(speaker.say(line, interrupt: false));
      });
    }
    _guard = Timer(ChangeOverView.tapGuard, () => _guarded = false);
  }

  void _start({bool ready = false}) {
    if (_done || !mounted) return;
    _done = true;
    _stopTransition();
    (ready ? widget.onReady ?? widget.onStart : widget.onStart)();
  }

  /// "I'm ready" (D58).
  void _sayReady() {
    if (_paused) return;
    _start(ready: true);
  }

  void _tapStart() {
    if (_guarded || _paused) return;
    _start();
  }

  void _tapSkip() {
    if (_guarded || _paused || _done) return;
    _done = true;
    _stopTransition();
    widget.onSkip();
  }

  @override
  void dispose() {
    _stopTransition();
    _guard.cancel();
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
    final sides = SetSides.of(exercise.exercise, perSide: perSide);
    final nearSide = sides.first ?? exercise.exercise.setup.nearSide;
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
      onPressed: () {
        _stopTransition();
        widget.onEnd();
      },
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
      Text('Up next', style: text.labelLarge?.copyWith(color: colors.accent)),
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
      _PositioningCard(
        key: Key(widget.turn ? 'change-over-turn' : 'change-over-positioning'),
        exercise: exercise.exercise,
        nearSide: nearSide,
        sides: sides,
        turn: widget.turn,
      ),
      const SizedBox(height: Spacing.l),
      Center(child: _FigureRing(exercise: exercise.exercise)),
      if (then != null) ...[
        const SizedBox(height: Spacing.m),
        Text(then, key: const Key('change-over-then'), style: muted),
      ],
    ];

    return VoiceTarget(
      onReady: _sayReady,
      child: Scaffold(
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

/// The exercise figure, framed like the demonstration (D58, no timer).
class _FigureRing extends StatelessWidget {
  const _FigureRing({required this.exercise});

  final ExerciseDefinition exercise;

  @override
  Widget build(BuildContext context) {
    return MovementFrame(
      key: const Key('change-over-ring'),
      size: 180,
      child: ExerciseFigure(exercise: exercise, size: 160),
    );
  }
}

/// The starting position is visible before a voice start can bypass setup.
class _PositioningCard extends StatelessWidget {
  const _PositioningCard({
    super.key,
    required this.exercise,
    required this.nearSide,
    required this.sides,
    required this.turn,
  });

  final ExerciseDefinition exercise;
  final Side? nearSide;
  final SetSides sides;
  final bool turn;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = CoachColors.of(context);
    return Container(
      padding: const EdgeInsets.all(Spacing.l),
      decoration: BoxDecoration(
        color: colors.accentTint,
        borderRadius: BorderRadius.circular(Radii.tile),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(
              turn ? Icons.switch_left : Icons.accessibility_new,
              color: colors.accent,
            ),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  positioningText(exercise, side: nearSide),
                  style: text.titleMedium,
                ),
                if (exercise.cameraView == CameraView.side)
                  Text(
                    'Keep your whole body in the picture',
                    style: text.bodyMedium,
                  ),
                if (sides.selfPaced case final other?)
                  Text(
                    'The ${sides.first!.name} leg is tracked. '
                    'Do the ${other.name} leg at your own pace.',
                    style: text.bodyMedium,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
