import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/choice_group.dart';
import '../../app/widgets/cue_banner.dart';
import '../../app/widgets/rep_counter.dart';
import '../../app/widgets/rep_row.dart';
import '../../app/widgets/safety_note.dart';
import 'camera_privacy_note.dart';
import 'coaching_controller.dart';
import 'debug_thresholds.dart';
import 'live_top_bar.dart';
import 'pose_spike/skeleton_painter.dart';
import 'privacy_mode.dart';
import 'target_guide_painter.dart';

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
    this.setNumber = 1,
    this.totalSets = 1,
    this.onSetStarted,
    this.onSetEnded,
    this.rating,
    this.onRate,
    this.saveFailed = false,
  });

  /// Which set of the run this screen coaches, from 1, of [totalSets]
  /// (M9). A set after the first skips the setup step.
  final int setNumber;
  final int totalSets;

  /// Called once when this set's screen opens.
  final VoidCallback? onSetStarted;

  /// Called when the coached part of the set ends, with its summary and,
  /// for a per-side exercise, the coached side (D29). For a per-side
  /// exercise this is before the other side's prompt, so the set can be
  /// saved even if the app closes during the other side.
  final void Function(ExerciseSummary summary, Side? coachedSide)? onSetEnded;

  /// The answer to "How did that feel?" (D30), asked on the last set's
  /// summary when [onRate] is given.
  final FeelRating? rating;
  final ValueChanged<FeelRating>? onRate;

  /// Saving part of the run failed: the summary says so and still shows
  /// the results.
  final bool saveFailed;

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
        setNumber: setNumber,
      ),
      totalSets: totalSets,
      onCoachedSideDone: onCoachedSideDone,
      onOtherSide: onOtherSide,
      onFinished: onFinished,
      onSetStarted: onSetStarted,
      onSetEnded: onSetEnded,
      rating: rating,
      onRate: onRate,
      saveFailed: saveFailed,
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
    required this.totalSets,
    this.onCoachedSideDone,
    this.onOtherSide,
    this.onFinished,
    this.onSetStarted,
    this.onSetEnded,
    this.rating,
    this.onRate,
    this.saveFailed = false,
  });

  final CoachingArgs args;
  final int totalSets;
  final VoidCallback? onSetStarted;
  final void Function(ExerciseSummary summary, Side? coachedSide)? onSetEnded;
  final FeelRating? rating;
  final ValueChanged<FeelRating>? onRate;
  final bool saveFailed;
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
    widget.onSetStarted?.call();
    // Start reading the stored privacy-mode choice now, so it is known by
    // the time the camera picture shows.
    ref.read(privacyModeProvider);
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
      // M9: every set is reported when its coached part ends.
      if (previous?.step == CoachingStep.live &&
          next.step != CoachingStep.live) {
        if (next.summary case final s?) {
          widget.onSetEnded?.call(
            s,
            next.step == CoachingStep.otherSide ? next.nearSide : null,
          );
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
        args: widget.args,
        totalSets: widget.totalSets,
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
        setNumber: widget.args.setNumber,
        totalSets: widget.totalSets,
        rating: widget.rating,
        onRate: widget.onRate,
        saveFailed: widget.saveFailed,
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
      appBar: AppBar(title: AppBarTitle(exercise.name)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Everything above the button scrolls, so large text fits on a
              // small phone (NF-8, M11).
              Expanded(
                child: ListView(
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
              const SizedBox(height: 8),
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

class _LiveStep extends ConsumerWidget {
  const _LiveStep({
    required this.state,
    required this.controller,
    required this.args,
    required this.totalSets,
  });

  final CoachingState state;
  final CoachingController controller;
  final CoachingArgs args;
  final int totalSets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = state.exercise!;
    final nearSide = state.nearSide;
    final privacy = privacyCoverShown(ref.watch(privacyModeProvider));
    final isHold = exercise.movement is HoldDefinition;
    final coaching = state.stage == CoachStage.coaching;
    final colors = CoachColors.of(context);
    final captionStyle = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: colors.onCameraMuted);
    final setLine = [
      if (args.perSide && nearSide != null) '${_cap(nearSide.name)} side',
      if (totalSets > 1) 'Set ${args.setNumber} of $totalSets',
    ].join(' · ');
    final topBar = LiveTopBar(
      onStop: controller.finish,
      privacyOn: privacy,
      onPrivacyChanged: (on) =>
          ref.read(privacyModeProvider.notifier).set(on: on),
    );
    const gap = SizedBox(height: Spacing.s);
    // At the accessibility text sizes the top bar scrolls with the rest, as
    // other screens' buttons do: pinned, it would leave little room for the
    // cue (NF-8).
    final topBarScrolls = actionsScrollWithContent(context);
    return Scaffold(
      backgroundColor: colors.camera,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: controller.buildPreview(
              overlay: Stack(
                key: const Key('live-overlay'),
                fit: StackFit.expand,
                children: [
                  // Privacy mode (D42, D43(h)): a solid cover between the
                  // camera picture and the skeleton. Detection runs the same.
                  if (privacy)
                    ColoredBox(
                      key: const Key('privacy-cover'),
                      color: colors.camera,
                    ),
                  CustomPaint(
                    painter: SkeletonPainter(
                      controller.latestFrame,
                      mirrorDisplay: controller.previewMirrored,
                      palette: colors.skeleton,
                      highlight: controller.highlight,
                    ),
                  ),
                  CustomPaint(
                    key: const Key('target-guide'),
                    painter: TargetGuidePainter(
                      controller.targetOverlay,
                      controller.latestFrame,
                      mirrorDisplay: controller.previewMirrored,
                      nearSide: nearSide,
                      color: colors.overlayLine,
                      reachedColor: colors.overlayReached,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (kDebugThresholdsEnabled)
                    _Banner(
                      color: colors.dev.warning,
                      textColor: colors.dev.onWarning,
                      text: 'DEBUG THRESHOLDS: made-up test values',
                    ),
                  if (!topBarScrolls) ...[topBar, gap],
                  // Cue card at the top, phase and set captions at the
                  // bottom, above the count. When large text does not fit
                  // on a small phone, this part scrolls (NF-8, M11 PR 2).
                  Expanded(
                    child: CustomScrollView(
                      key: const Key('live-body'),
                      slivers: [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // The exercise's name, for screen readers
                              // only: the live step shows no title.
                              Semantics(
                                header: true,
                                label: exercise.name,
                                child: const SizedBox.shrink(),
                              ),
                              if (topBarScrolls) ...[topBar, gap],
                              if (!coaching)
                                // Framing, paused and upside-down prompts;
                                // the wording ("Paused. ...") tells them
                                // apart.
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: Spacing.s,
                                  ),
                                  child: CueBanner(
                                    key: const Key('framing-prompt'),
                                    kind: CueBannerKind.prompt,
                                    text: _framingText(state, nearSide),
                                  ),
                                ),
                              if (state.cueText case final cue?)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: Spacing.s,
                                  ),
                                  child: CueBanner(
                                    key: const Key('form-cue'),
                                    kind: CueBannerKind.formCue,
                                    text: cue,
                                  ),
                                ),
                              const Spacer(),
                              Center(
                                child: DecoratedBox(
                                  // Opaque, so the caption keeps its
                                  // contrast over a bright picture.
                                  decoration: BoxDecoration(
                                    color: colors.camera,
                                    borderRadius: BorderRadius.circular(
                                      Radii.tile,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Spacing.m,
                                      vertical: Spacing.xs,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          switch (state.stage) {
                                            CoachStage.framing =>
                                              'Getting ready',
                                            CoachStage.paused => 'Paused',
                                            CoachStage.coaching => _phaseLabel(
                                              state.phase,
                                            ),
                                          },
                                          key: const Key('phase'),
                                          textAlign: TextAlign.center,
                                          style: captionStyle?.copyWith(
                                            color: colors.onCamera,
                                          ),
                                        ),
                                        if (setLine.isNotEmpty)
                                          Text(
                                            setLine,
                                            key: const Key('live-set'),
                                            textAlign: TextAlign.center,
                                            style: captionStyle,
                                          ),
                                        if (!kReleaseMode)
                                          Text(
                                            '${state.processedFps ?? '-'} fps',
                                            style: captionStyle,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // The count stays pinned at the bottom: at large text the
                  // part above it scrolls, so a long cue cannot push it off
                  // the screen of someone standing 2 m away (developer's
                  // decision, 6 Dec).
                  gap,
                  Center(
                    child: isHold
                        ? RepCounterView.hold(
                            seconds: state.heldSeconds,
                            targetSeconds: args.targetHoldSeconds,
                            active: coaching,
                            valueKey: const Key('count'),
                          )
                        : RepCounterView.reps(
                            count: state.repCount,
                            target: args.targetReps,
                            active: coaching,
                            valueKey: const Key('count'),
                          ),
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
    FramingProblem.wrongSide || FramingProblem.upsideDown =>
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

String _clock(int seconds) => RepCounterView.clock(seconds);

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

/// The pain note on the last set's summary (D30). It gives no reason for
/// the pain (NF-6).
const painNoteText =
    'If an exercise caused pain, stop doing it and speak to a health '
    'professional.';

/// "Too easy", "About right", "Too hard" (D30).
String feelRatingLabel(FeelRating rating) => switch (rating) {
  FeelRating.tooEasy => 'Too easy',
  FeelRating.aboutRight => 'About right',
  FeelRating.tooHard => 'Too hard',
};

/// FC-7: the set summary (M9). Reps (or hold time); the self-reported other
/// side of a per-side exercise (D29); the rep row (D44): one marker per rep
/// saying whether it had a form cue, "N of M reps without a form cue" and
/// the cued reps with their history labels; then the cues given. After the
/// last set only: "How did that feel?" (D30) and the pain note.
///
/// Back does what the main button does: the set is kept (developer's
/// decision, 28 Nov).
///
/// Known limitation (D44): the wall slide cannot detect half reps
/// (`partial_range` is disabled), so a half rep shows as having no form
/// cue.
class _SummaryStep extends StatelessWidget {
  const _SummaryStep({
    required this.exercise,
    required this.state,
    required this.onDone,
    this.setNumber = 1,
    this.totalSets = 1,
    this.rating,
    this.onRate,
    this.saveFailed = false,
  });

  final ExerciseDefinition exercise;
  final CoachingState state;
  final VoidCallback onDone;
  final int setNumber;
  final int totalSets;
  final FeelRating? rating;
  final ValueChanged<FeelRating>? onRate;
  final bool saveFailed;

  bool get _last => setNumber >= totalSets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = state.summary!;
    final byRule = summary.flaggedRepsByRule;
    final rulesById = {for (final r in exercise.rules) r.id: r};
    final row = RepRow.of(
      summary.reps,
      (ruleId) => exercise.historyLabels[ruleId] ?? fallbackHistoryLabel,
    );
    final scrollActions = actionsScrollWithContent(context);
    final done = PrimaryButton(
      key: const Key('summary-done'),
      label: _last ? 'Done' : 'Rest before set ${setNumber + 1}',
      onPressed: onDone,
    );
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
          title: AppBarTitle(exercise.name),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (kDebugThresholdsEnabled)
                  _Banner(
                    color: CoachColors.of(context).dev.warning,
                    textColor: CoachColors.of(context).dev.onWarning,
                    text: 'DEBUG THRESHOLDS: made-up test values',
                  ),
                Expanded(
                  child: ListView(
                    children: [
                      if (totalSets > 1)
                        Text(
                          'Set $setNumber of $totalSets',
                          key: const Key('summary-set'),
                          style: theme.textTheme.labelLarge,
                        ),
                      ScreenHeading(
                        summary.isHold
                            ? 'Held for ${_clock(summary.held.inSeconds)}'
                            : '${summary.repCount} '
                                  '${summary.repCount == 1 ? 'rep' : 'reps'}',
                        key: const Key('summary-count'),
                        style: theme.textTheme.displaySmall,
                      ),
                      if (state.otherSide case final other?) ...[
                        Text(
                          '${_cap(other.side.other.name)} side, tracked',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: Spacing.s),
                        Text(
                          otherSideText(other),
                          key: const Key('summary-other-side'),
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                      if (saveFailed) ...[
                        const SizedBox(height: Spacing.m),
                        const _SaveFailedNote(),
                      ],
                      if (!summary.isHold && row.total > 0) ...[
                        const SizedBox(height: Spacing.l),
                        RepRowView(key: const Key('rep-row'), row: row),
                        const SizedBox(height: Spacing.m),
                        Text(
                          repRowTotalText(row),
                          key: const Key('rep-row-total'),
                          style: theme.textTheme.titleMedium,
                        ),
                        for (final group in row.cued)
                          Padding(
                            padding: const EdgeInsets.only(top: Spacing.xs),
                            child: Text(
                              cuedRepsText(group),
                              key: ValueKey('cued-${group.label}'),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                      ],
                      if (byRule.isNotEmpty) ...[
                        const SizedBox(height: Spacing.l),
                        Semantics(
                          header: true,
                          child: Text(
                            'Cues given',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        for (final MapEntry(key: id, value: n)
                            in byRule.entries)
                          _CueGivenRow(
                            cue: exercise.cues[rulesById[id]?.cueId] ?? id,
                            count: '$n ${n == 1 ? 'rep' : 'reps'}',
                            stacked: scrollActions,
                          ),
                      ],
                      if (_last) ...[
                        if (onRate case final rate?) ...[
                          const SizedBox(height: Spacing.xl),
                          Semantics(
                            header: true,
                            child: Text(
                              'How did that feel?',
                              key: const Key('feel-question'),
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(height: Spacing.s),
                          ChoiceGroup<FeelRating>(
                            choices: [
                              for (final r in FeelRating.values)
                                Choice(r, feelRatingLabel(r)),
                            ],
                            selected: rating,
                            onSelected: rate,
                          ),
                          if (rating != null) ...[
                            const SizedBox(height: Spacing.s),
                            Text(
                              'Thanks. You can change your answer before '
                              'you leave.',
                              key: const Key('feel-thanks'),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ],
                        const SizedBox(height: Spacing.l),
                        const SafetyNote(
                          key: Key('pain-note'),
                          text: painNoteText,
                        ),
                      ],
                      if (!kReleaseMode && state.performance != null)
                        Padding(
                          padding: const EdgeInsets.only(top: Spacing.l),
                          child: SelectableText(
                            state.performance!,
                            style: const TextStyle(
                              fontFamily: 'Courier',
                              fontSize: 11,
                            ),
                          ),
                        ),
                      if (scrollActions) ...[
                        const SizedBox(height: Spacing.l),
                        done,
                      ],
                    ],
                  ),
                ),
                if (!scrollActions) ...[
                  const SizedBox(height: Spacing.m),
                  done,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One cue of the summary's "Cues given" list and how many reps it was
/// given on. Side by side, or stacked at large text (NF-8), so neither
/// text is squeezed out.
class _CueGivenRow extends StatelessWidget {
  const _CueGivenRow({
    required this.cue,
    required this.count,
    required this.stacked,
  });

  final String cue;
  final String count;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cueText = Text(cue, style: text.bodyLarge);
    final countText = Text(count, style: text.titleMedium);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.s),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [cueText, countText],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: cueText),
                const SizedBox(width: Spacing.m),
                countText,
              ],
            ),
    );
  }
}

/// Saving failed (error role: near-black with an icon, never red). The
/// results stay on screen.
class _SaveFailedNote extends StatelessWidget {
  const _SaveFailedNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.error;
    return Row(
      key: const Key('summary-save-failed'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Icon(Icons.error_outline, color: color)),
        const SizedBox(width: Spacing.s),
        Expanded(
          child: Text(
            "Part of this run couldn't be saved, so History may not have "
            'all of it. Your results are still shown here.',
            style: theme.textTheme.bodyLarge?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
