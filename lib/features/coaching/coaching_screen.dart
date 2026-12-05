import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import 'camera_privacy_note.dart';
import 'coaching_controller.dart';
import 'debug_thresholds.dart';
import 'pose_spike/skeleton_painter.dart';

/// Coaches one exercise live: setup guidance (PP-1), framing check (PP-2),
/// skeleton overlay with reps or hold time (FC-1, FC-6), cues (FC-4, FC-5),
/// pause when out of frame (PP-5) and an end-of-exercise summary (FC-7).
///
/// Front camera, portrait only (D14, D23).
///
/// It wraps itself in a [ProviderScope] so it also runs where there is none
/// above it. Inside the app that nested scope overrides nothing, so
/// Riverpod keeps every provider, the per-run controller included, in the
/// app's root container: the app's overrides apply and the exercise data is
/// loaded once. The controller is auto-disposed, so leaving the screen
/// stops the camera and speech.
class CoachingScreen extends StatelessWidget {
  const CoachingScreen({
    super.key,
    required this.exerciseId,
    this.nearSide,
    this.targetReps,
    this.targetHoldSeconds,
    this.perSide = false,
    this.onCoachedSideDone,
    this.onOtherSide,
    this.onFinished,
  });

  /// An id from `assets/exercises/`, e.g. `wall_slide`.
  final String exerciseId;

  /// The side facing the camera in a side view; `null` uses the side the
  /// exercise data names (D15).
  final Side? nearSide;

  /// Ends a rep exercise by itself after this many reps; `null` leaves it
  /// to the Finish button.
  final int? targetReps;

  /// Ends a hold by itself after this many seconds held; `null` leaves it
  /// to the Finish button.
  final int? targetHoldSeconds;

  /// The dosage is per side: after the coached side, the other side is
  /// done at the user's own pace and confirmed with Done or Skip (D29).
  final bool perSide;

  /// For a per-side exercise: called with the coached side's summary and
  /// side as soon as that side ends, before the other side's prompt, so the
  /// set can be saved even if the app closes during the other side (D29).
  final void Function(ExerciseSummary summary, Side coachedSide)?
  onCoachedSideDone;

  /// For a per-side exercise: called when the user taps Done or Skip (or
  /// Back, which counts as Skip) for the other side (D29).
  final void Function(SelfReportedSide other)? onOtherSide;

  /// Called with the coached side's summary and, for a per-side exercise,
  /// the self-reported other side, when the person leaves the summary step.
  /// Defaults to popping the route with the summary as its result.
  final CoachingFinished? onFinished;

  @override
  Widget build(BuildContext context) => ProviderScope(
    child: _CoachingView(
      args: (
        exerciseId: exerciseId,
        nearSide: nearSide,
        targetReps: targetReps,
        targetHoldSeconds: targetHoldSeconds,
        perSide: perSide,
      ),
      onCoachedSideDone: onCoachedSideDone,
      onOtherSide: onOtherSide,
      onFinished: onFinished,
    ),
  );
}

/// What [CoachingScreen.onFinished] gets: the coached (measured) side, and
/// the other side of a per-side exercise as the user reported it (D29).
typedef CoachingFinished =
    void Function(ExerciseSummary summary, SelfReportedSide? otherSide);

class _CoachingView extends ConsumerStatefulWidget {
  const _CoachingView({
    required this.args,
    this.onCoachedSideDone,
    this.onOtherSide,
    this.onFinished,
  });

  final CoachingArgs args;
  final void Function(ExerciseSummary summary, Side coachedSide)?
  onCoachedSideDone;
  final void Function(SelfReportedSide other)? onOtherSide;
  final CoachingFinished? onFinished;

  @override
  ConsumerState<_CoachingView> createState() => _CoachingViewState();
}

class _CoachingViewState extends ConsumerState<_CoachingView>
    with WidgetsBindingObserver {
  CoachingController get _controller =>
      ref.read(coachingControllerProvider(widget.args).notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // FrameGeometry assumes a portrait-up UI (D23).
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive || AppLifecycleState.paused:
        _controller.onInterrupted();
      case AppLifecycleState.resumed:
        _controller.onResumed();
      default:
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(coachingControllerProvider(widget.args), (previous, next) {
      // D29: the coached side is reported when it ends, the other side when
      // the user answers for it.
      if (previous?.step != CoachingStep.otherSide &&
          next.step == CoachingStep.otherSide) {
        if ((next.summary, next.nearSide) case (final s?, final side?)) {
          widget.onCoachedSideDone?.call(s, side);
        }
      }
      if (previous?.otherSide == null) {
        if (next.otherSide case final other?) widget.onOtherSide?.call(other);
      }
    });
    final state = ref.watch(coachingControllerProvider(widget.args));
    final exercise = state.exercise;
    if (state.error != null && state.step != CoachingStep.summary) {
      return Scaffold(
        appBar: AppBar(),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(state.error!),
        ),
      );
    }
    if (exercise == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return switch (state.step) {
      CoachingStep.cameraPrivacy => _CameraPrivacyStep(
        exercise: exercise,
        onContinue: _controller.acknowledgeCameraPrivacy,
      ),
      CoachingStep.setup => _SetupStep(
        exercise: exercise,
        nearSide: state.nearSide,
        onStart: _controller.startLive,
      ),
      CoachingStep.live when state.cameraDenied => _CameraDeniedStep(
        exercise: exercise,
        onRetry: _controller.retryCamera,
      ),
      CoachingStep.live => _LiveStep(
        state: state,
        controller: _controller,
        nearSide: state.nearSide,
      ),
      CoachingStep.otherSide => _OtherSideStep(
        exercise: exercise,
        state: state,
        onDone: () => _controller.confirmOtherSide(done: true),
        onSkip: () => _controller.confirmOtherSide(done: false),
      ),
      CoachingStep.summary => _SummaryStep(
        exercise: exercise,
        state: state,
        onDone: () {
          final summary = state.summary!;
          if (widget.onFinished case final f?) {
            f(summary, state.otherSide);
          } else {
            Navigator.of(context).pop(summary);
          }
        },
      ),
    };
  }
}

String _viewLabel(CameraView view) => switch (view) {
  CameraView.front => 'Face the phone',
  CameraView.side => 'Stand side-on to the phone',
};

/// PP-1: the required view, which side faces the camera, the leading foot
/// and phone placement, before every exercise.
class _SetupStep extends StatelessWidget {
  const _SetupStep({
    required this.exercise,
    required this.nearSide,
    required this.onStart,
  });

  final ExerciseDefinition exercise;
  final Side? nearSide;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leading = nearSide == null
        ? null
        : exercise.setup.leadingFootFor(nearSide!);
    final facts = [
      (Icons.videocam, _viewLabel(exercise.cameraView)),
      if (nearSide case final side?)
        (Icons.switch_left, '${_cap(side.name)} side faces the phone'),
      if (leading != null)
        (Icons.directions_walk, '${_cap(leading.name)} foot in front'),
      (Icons.stay_current_portrait, 'Phone upright, front camera'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(exercise.name)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Set up', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 12),
              for (final (icon, text) in facts)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(icon, color: theme.colorScheme.primary),
                  title: Text(text, style: theme.textTheme.titleMedium),
                ),
              const Divider(),
              Expanded(
                child: ListView(
                  children: [
                    for (final (i, step)
                        in exercise.setup.stepsFor(nearSide).indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          '${i + 1}. $step',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'Counting starts by itself once the camera can see '
                      'you. Nothing from the camera is saved or sent.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              FilledButton(onPressed: onStart, child: const Text("I'm set up")),
            ],
          ),
        ),
      ),
    );
  }
}

/// ON-3: how the camera is used, shown before the first camera permission
/// request (D28: moved here from onboarding, so it appears when it matters).
class _CameraPrivacyStep extends StatelessWidget {
  const _CameraPrivacyStep({required this.exercise, required this.onContinue});

  final ExerciseDefinition exercise;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) => CameraPrivacyNote(
    title: exercise.name,
    purpose:
        'During an exercise the app uses the front camera to follow how '
        'you move.',
    startsWhen: 'the exercise starts',
    onContinue: onContinue,
  );
}

/// ON-4: camera access is off. Says how to turn it on; never crashes, and
/// the person can go back to the exercise screen.
class _CameraDeniedStep extends StatelessWidget {
  const _CameraDeniedStep({required this.exercise, required this.onRetry});

  final ExerciseDefinition exercise;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    return Scaffold(
      appBar: AppBar(title: Text(exercise.name)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Camera access is off',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                'Coaching needs the camera to see your movement. Frames are '
                'processed on this phone and never saved or sent.',
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              Text('To turn it on:', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                isIOS
                    ? '1. Open the Settings app.\n'
                          '2. Scroll down and tap Posture Coach.\n'
                          '3. Turn on Camera.\n'
                          '4. Come back here and tap Try again.'
                    : '1. Open the Settings app.\n'
                          '2. Tap Apps, then Posture Coach, then '
                          'Permissions.\n'
                          '3. Tap Camera and allow it.\n'
                          '4. Come back here and tap Try again.',
                key: const Key('camera-denied-steps'),
                style: theme.textTheme.bodyLarge,
              ),
              const Spacer(),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      ),
    );
  }
}

String _cap(String s) => s[0].toUpperCase() + s.substring(1);

/// `leftAnkle` → "left ankle".
String jointLabel(Joint joint) => joint.name.replaceAllMapped(
  RegExp('[A-Z]'),
  (m) => ' ${m[0]!.toLowerCase()}',
);

class _LiveStep extends StatelessWidget {
  const _LiveStep({
    required this.state,
    required this.controller,
    required this.nearSide,
  });

  final CoachingState state;
  final CoachingController controller;
  final Side? nearSide;

  @override
  Widget build(BuildContext context) {
    final exercise = state.exercise!;
    final isHold = exercise.movement is HoldDefinition;
    final coaching = state.stage == CoachStage.coaching;
    final colors = CoachColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.camera,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: controller.buildPreview(
              overlay: CustomPaint(
                painter: SkeletonPainter(
                  controller.latestFrame,
                  mirrorDisplay: controller.previewMirrored,
                  palette: colors.skeleton,
                  highlight: controller.highlight,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (kDebugThresholdsEnabled)
                    _Banner(
                      color: colors.dev.warning,
                      textColor: colors.dev.onWarning,
                      text: 'DEBUG THRESHOLDS: made-up test values',
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _Panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                exercise.name,
                                style: TextStyle(
                                  color: colors.onCamera,
                                  fontSize: 18,
                                ),
                              ),
                              Text(
                                switch (state.stage) {
                                  CoachStage.framing => 'Getting ready',
                                  CoachStage.paused => 'Paused',
                                  CoachStage.coaching => _phaseLabel(
                                    state.phase,
                                  ),
                                },
                                key: const Key('phase'),
                                style: TextStyle(color: colors.onCameraMuted),
                              ),
                              if (!kReleaseMode)
                                Text(
                                  '${state.processedFps ?? '-'} fps',
                                  style: TextStyle(
                                    color: colors.onCameraMuted,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _Panel(
                        child: Column(
                          children: [
                            Text(
                              isHold
                                  ? _clock(state.heldSeconds)
                                  : '${state.repCount}',
                              key: const Key('count'),
                              style: TextStyle(
                                color: coaching
                                    ? colors.onCamera
                                    : colors.onCameraMuted,
                                fontSize: 64,
                                fontWeight: FontWeight.bold,
                                height: 1,
                              ),
                            ),
                            Text(
                              isHold ? 'held' : 'reps',
                              style: TextStyle(color: colors.onCameraMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (!coaching)
                    // Framing and paused prompts: a white card; the wording
                    // ("Paused. ...") tells them apart, not a colour.
                    _Banner(
                      color: scheme.surface,
                      textColor: scheme.onSurface,
                      text: _framingText(state, nearSide),
                    ),
                  const Spacer(),
                  if (state.cueText case final cue?)
                    // Form cue: the neutral cue-marker colour, never red
                    // (no grading colours, principle 1).
                    _Banner(
                      color: colors.cueMarker,
                      textColor: colors.onCueMarker,
                      text: cue,
                    ),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: controller.finish,
                    child: const Text('Finish'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _framingText(CoachingState state, Side? nearSide) {
  final lead = state.stage == CoachStage.paused ? 'Paused. ' : '';
  return switch (state.problem) {
    FramingProblem.none => '${lead}Hold still, starting…',
    FramingProblem.wrongSide =>
      '$lead${framingPrompt(state.problem, nearSide)}',
    FramingProblem.notInFrame =>
      '$lead${framingPrompt(state.problem, nearSide)}'
          '${state.missing.isEmpty || state.missing.length > 4 ? '' : '\nCannot see: ${state.missing.map(jointLabel).join(', ')}'}',
  };
}

String _phaseLabel(MovementPhase phase) => switch (phase) {
  MovementPhase.waiting => 'Go to the start position',
  MovementPhase.top => 'Start position',
  MovementPhase.descending => 'Moving out',
  MovementPhase.bottom => 'End position',
  MovementPhase.ascending => 'Coming back',
  MovementPhase.holding => 'Holding',
};

String _clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: CoachColors.of(context).camera.withValues(alpha: 0.54),
      borderRadius: BorderRadius.circular(8),
    ),
    child: child,
  );
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.textColor,
    required this.text,
  });

  final Color color;
  final Color textColor;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: textColor,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// D29: the other side of a per-side exercise. The camera is off and
/// nothing is measured; no timer decides when it is done. Done credits the
/// set; Skip (or Back) keeps the coached side's work without crediting
/// this side.
class _OtherSideStep extends StatelessWidget {
  const _OtherSideStep({
    required this.exercise,
    required this.state,
    required this.onDone,
    required this.onSkip,
  });

  final ExerciseDefinition exercise;
  final CoachingState state;
  final VoidCallback onDone;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = state.summary!;
    final coached = _cap(state.nearSide!.name);
    final isHold = summary.isHold;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onSkip();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(exercise.name),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isHold
                      ? '$coached side done: held for '
                            '${_clock(summary.held.inSeconds)}'
                      : '$coached side done: ${summary.repCount} '
                            '${summary.repCount == 1 ? 'rep' : 'reps'}',
                  key: const Key('coached-side-result'),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView(
                    children: [
                      Text(
                        otherSidePrompt(isHold: isHold),
                        key: const Key('other-side-prompt'),
                        style: theme.textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  key: const Key('other-side-done'),
                  onPressed: onDone,
                  child: const Text('Done'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('other-side-skip'),
                  onPressed: onSkip,
                  child: const Text('Skip'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Right side: done at your own pace, not tracked" or "Right side:
/// skipped" (D29).
String otherSideText(SelfReportedSide other) =>
    '${_cap(other.side.name)} side: '
    '${other.done ? 'done at your own pace, not tracked' : 'skipped'}';

/// FC-7: reps (or hold time) and the reps each rule flagged, and the
/// self-reported other side of a per-side exercise (D29). Back does what
/// Done does: the set is kept (developer's decision, 28 Nov).
class _SummaryStep extends StatelessWidget {
  const _SummaryStep({
    required this.exercise,
    required this.state,
    required this.onDone,
  });

  final ExerciseDefinition exercise;
  final CoachingState state;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = state.summary!;
    final byRule = summary.flaggedRepsByRule;
    final rulesById = {for (final r in exercise.rules) r.id: r};
    // System Back (Android) counts as Done, so the set is kept for every
    // exercise, as a per-side set already is from the moment its coached
    // side ends (D29). On iOS, canPop: false turns the edge swipe off here,
    // as on the other-side step, so Done is the way out.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onDone();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(exercise.name),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (kDebugThresholdsEnabled)
                  _Banner(
                    color: CoachColors.of(context).dev.warning,
                    textColor: CoachColors.of(context).dev.onWarning,
                    text: 'DEBUG THRESHOLDS: made-up test values',
                  ),
                Text(
                  summary.isHold
                      ? 'Held for ${_clock(summary.held.inSeconds)}'
                      : '${summary.repCount} reps',
                  key: const Key('summary-count'),
                  style: theme.textTheme.displaySmall,
                ),
                if (state.otherSide case final other?) ...[
                  Text(
                    '${_cap(other.side.other.name)} side, tracked',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    otherSideText(other),
                    key: const Key('summary-other-side'),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
                const SizedBox(height: 8),
                if (!summary.isHold)
                  Text(
                    summary.flaggedRepCount == 0
                        ? 'No form cues were given.'
                        : '${summary.flaggedRepCount} of ${summary.repCount} '
                              'reps had a form cue:',
                    style: theme.textTheme.titleMedium,
                  ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final MapEntry(key: id, value: n) in byRule.entries)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            exercise.cues[rulesById[id]?.cueId] ?? id,
                          ),
                          trailing: Text(
                            '$n ${n == 1 ? 'rep' : 'reps'}',
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      if (!kReleaseMode && state.performance != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: SelectableText(
                            state.performance!,
                            style: const TextStyle(
                              fontFamily: 'Courier',
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                FilledButton(onPressed: onDone, child: const Text('Done')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
