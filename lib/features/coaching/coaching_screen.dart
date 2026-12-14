import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/cue_banner.dart';
import '../../app/widgets/note_page.dart';
import '../../app/widgets/rep_counter.dart';
import '../../app/widgets/rep_row.dart';
import '../../app/widgets/rest_timer.dart';
import '../../app/widgets/safety_note.dart';
import 'camera_privacy_note.dart';
import 'coaching_controller.dart';
import 'debug_thresholds.dart';
import 'live_top_bar.dart';
import 'skeleton_painter.dart';
import 'privacy_mode.dart';
import 'run_countdown.dart';
import 'set_comparison.dart';
import 'setup_illustration.dart';
import 'set_cue_reminder.dart';
import 'target_guide_painter.dart';
import '../voice/voice_targets.dart';

/// Coaches one exercise live: setup guidance (PP-1), framing check (PP-2),
/// skeleton overlay with reps or hold time (FC-1, FC-6), cues (FC-4, FC-5),
/// pause when out of frame (PP-5) and an end-of-exercise summary (FC-7).
///
/// Front camera, portrait only (D14, D23).
///
/// Each set scopes the controller and the callback for its upcoming rest.
/// The enclosing app still supplies the camera and speech factories.
/// Disposing the set stops its camera and speech.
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
    this.onSecondSideEnded,
    this.previousSet,
    this.onNextSet,
    this.saveFailed = false,
    this.lastSetLabel = 'Done',
    this.onPendingRepsChanged,
    this.onPause,
    this.paused = false,
    this.isPaused,
    this.rest,
    this.startLive = false,
    this.runKey,
    this.summaryGuidance,
  });

  final SummaryGuidance? summaryGuidance;

  /// Reads whether the run is paused now, for the summary's rest countdown
  /// (asked on each tick, so it stops while the app is hidden).
  final ValueGetter<bool>? isPaused;

  /// The rest counted down on this set's summary (D58); `null` for none:
  /// the summary's button then leaves it.
  final SummaryRest? rest;

  /// Skip the setup step and start the live step at once ("I'm ready" on
  /// the change-over, D58). The camera note still shows first if it has not
  /// been seen.
  final bool startLive;

  /// For a set coached on both sides (R6): called with the second side's
  /// summary and side when that side ends. [onSetEnded] had the first.
  final void Function(ExerciseSummary summary, Side coachedSide)?
  onSecondSideEnded;

  /// Tracked results of the immediately preceding set in this exercise step.
  final TrackedSet? previousSet;

  /// Advances to the next set with the tracked results from this summary.
  final ValueChanged<TrackedSet>? onNextSet;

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

  /// The last set's summary button: "Done" for a single exercise, "Next
  /// exercise" or "See summary" in a routine (R3).
  final String lastSetLabel;

  /// Whether ending now would discard counted reps in the active set.
  final ValueChanged<bool>? onPendingRepsChanged;

  /// Shows a pause button on the live step (R3). Called when it is tapped;
  /// the routine runner then sets [paused].
  final VoidCallback? onPause;

  /// The routine run is paused (R3): the camera stops, and the set goes
  /// back to its setup step, so resuming re-runs setup before counting
  /// again. The reps so far are kept.
  final bool paused;

  /// The routine run and step this set belongs to, so two steps of the
  /// same exercise never share a controller (R3). Null outside a routine.
  final Object? runKey;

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

  bool get _runPaused => paused || (isPaused?.call() ?? false);

  bool _canAutoStartSet() =>
      !_runPaused &&
      switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => false,
        _ => true,
      };

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      summaryGuidanceProvider.overrideWithValue((complete) {
        final line = summaryGuidance?.call(complete);
        return _canAutoStartSet() ? line : null;
      }),
      startingSummaryRestProvider.overrideWithValue(
        () => _runPaused ? null : rest?.seconds,
      ),
      canAutoStartSetProvider.overrideWithValue(_canAutoStartSet),
    ],
    child: _CoachingView(
      args: (
        exerciseId: exerciseId,
        nearSide: nearSide,
        targetReps: targetReps,
        targetHoldSeconds: targetHoldSeconds,
        perSide: perSide,
        setNumber: setNumber,
        runKey: runKey,
      ),
      totalSets: totalSets,
      onCoachedSideDone: onCoachedSideDone,
      onOtherSide: onOtherSide,
      onFinished: onFinished,
      onSetStarted: onSetStarted,
      onSetEnded: onSetEnded,
      onSecondSideEnded: onSecondSideEnded,
      previousSet: previousSet,
      onNextSet: onNextSet,
      saveFailed: saveFailed,
      lastSetLabel: lastSetLabel,
      onPendingRepsChanged: onPendingRepsChanged,
      onPause: onPause,
      paused: paused,
      isPaused: isPaused,
      rest: rest,
      startLive: startLive,
    ),
  );
}

/// The rest counted down on a set's summary (D58): [seconds] long, with
/// [text] saying what starts when it ends, given the time left as m:ss.
@immutable
class SummaryRest {
  const SummaryRest({required this.seconds, required this.text});

  final int seconds;
  final String Function(String clock) text;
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
    this.onSecondSideEnded,
    this.previousSet,
    this.onNextSet,
    this.saveFailed = false,
    this.lastSetLabel = 'Done',
    this.onPendingRepsChanged,
    this.onPause,
    this.paused = false,
    this.isPaused,
    this.rest,
    this.startLive = false,
  });

  final ValueGetter<bool>? isPaused;
  final SummaryRest? rest;
  final bool startLive;
  final CoachingArgs args;
  final int totalSets;
  final VoidCallback? onSetStarted;
  final void Function(ExerciseSummary summary, Side? coachedSide)? onSetEnded;
  final void Function(ExerciseSummary summary, Side coachedSide)?
  onSecondSideEnded;
  final TrackedSet? previousSet;
  final ValueChanged<TrackedSet>? onNextSet;
  final bool saveFailed;
  final String lastSetLabel;
  final ValueChanged<bool>? onPendingRepsChanged;
  final VoidCallback? onPause;
  final bool paused;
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
    _startLiveOnSetup = widget.startLive;
  }

  /// "I'm ready" on the change-over (D58): start counting as soon as the
  /// set reaches its setup step, once. If the camera note shows first, the
  /// user goes on by hand.
  var _startLiveOnSetup = false;

  @override
  void didUpdateWidget(_CoachingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // R3: the routine was paused (pause sheet or leaving the app).
    // Deferred: providers must not change while the tree is building.
    if (widget.paused && !oldWidget.paused) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.paused) _controller.pauseForRun();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      // In a routine, leaving the app pauses the run (R3): the set goes
      // back to setup with the camera off at once, since no frame (and so
      // no didUpdateWidget) comes while the app is hidden, and coming back
      // must not restart the camera under the pause sheet.
      case AppLifecycleState.hidden || AppLifecycleState.paused
          when widget.onPause != null:
        _controller.pauseForRun();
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
      if (_startLiveOnSetup && next.exercise != null) {
        if (next.step == CoachingStep.setup && !widget.paused) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !widget.paused) _controller.startLive();
          });
        }
        if (next.step != CoachingStep.setup || !widget.paused) {
          _startLiveOnSetup = false;
        }
      }
      // A paused live set returns to setup with its count intact. The
      // tracked side is saved as soon as it ends, before any self-report.
      bool pending(CoachingState? s) =>
          s != null &&
          (s.step == CoachingStep.live || s.step == CoachingStep.setup) &&
          s.repCount > 0;
      if (pending(previous) != pending(next)) {
        widget.onPendingRepsChanged?.call(pending(next));
      }
      // D29: the coached side is reported when it ends, the other side when
      // the user answers for it.
      if (previous?.step != CoachingStep.otherSide &&
          next.step == CoachingStep.otherSide) {
        if ((next.summary, next.coachedSide) case (final s?, final side?)) {
          widget.onCoachedSideDone?.call(s, side);
        }
      }
      // M9: every set is reported when its coached part ends; R6: a
      // second coached side when it ends, after the first.
      if (previous?.step == CoachingStep.live &&
          next.step != CoachingStep.live) {
        if ((next.summary, next.firstSideSummary, next.coachedSide) case (
          final s?,
          _?,
          final side?,
        )) {
          widget.onSecondSideEnded?.call(s, side);
        } else if (next.summary case final s?) {
          widget.onSetEnded?.call(s, next.coachedSide);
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
      CoachingStep.setup => VoiceTarget(
        onReady: () {
          if (!widget.paused) _controller.startLive();
        },
        readyAfterResume: true,
        child: _SetupStep(
          exercise: exercise,
          nearSide: state.nearSide,
          coachedSide: state.coachedSide,
          onStart: _controller.startLive,
        ),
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
        onPause: widget.onPause,
      ),
      CoachingStep.switchSide => VoiceTarget(
        onReady: () {
          if (!widget.paused) _controller.startSecondSide();
        },
        child: _SwitchSideStep(
          exercise: exercise,
          state: state,
          paused: widget.paused,
          onStart: () => _controller.startSecondSide(),
        ),
      ),
      CoachingStep.otherSide => _OtherSideStep(
        exercise: exercise,
        state: state,
        onDone: () => _controller.confirmOtherSide(done: true),
        onSkip: () => _controller.confirmOtherSide(done: false),
      ),
      CoachingStep.summary => _summary(state, exercise),
    };
  }

  Widget _summary(CoachingState state, ExerciseDefinition exercise) {
    final summary = state.summary!;
    final side = state.coachedSide;
    final TrackedSet tracked = [
      if ((state.firstSideSummary, side) case (final first?, final last?))
        (last.other, first),
      (side, summary),
    ];
    void done() {
      _controller.stopGuidance();
      if (widget.onNextSet case final next?) {
        next(tracked);
      } else if (widget.onFinished case final f?) {
        f(summary, state.otherSide);
      } else {
        Navigator.of(context).pop(summary);
      }
    }

    final rest = widget.rest;
    if (rest == null) {
      return VoiceTarget(
        // "I'm ready" moves on as the button does.
        onReady: done,
        child: _SummaryStep(
          exercise: exercise,
          state: state,
          tracked: tracked,
          previousSet: widget.previousSet,
          setNumber: widget.args.setNumber,
          totalSets: widget.totalSets,
          saveFailed: widget.saveFailed,
          lastSetLabel: widget.lastSetLabel,
          onDone: done,
        ),
      );
    }
    return RunCountdown(
      seconds: rest.seconds,
      isPaused: () => widget.paused || (widget.isPaused?.call() ?? false),
      onOver: done,
      onFiveLeft: _controller.remindRest,
      builder: (context, left, total, startNow) => _SummaryStep(
        exercise: exercise,
        state: state,
        tracked: tracked,
        previousSet: widget.previousSet,
        setNumber: widget.args.setNumber,
        totalSets: widget.totalSets,
        saveFailed: widget.saveFailed,
        lastSetLabel: widget.lastSetLabel,
        onDone: startNow,
        rest: (left: left, total: total, text: rest.text(restClock(left))),
      ),
    );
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
    this.coachedSide,
  });

  final ExerciseDefinition exercise;
  final Side? nearSide;
  final VoidCallback onStart;

  /// The side being coached, for a per-side exercise (R6).
  final Side? coachedSide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leading = nearSide == null
        ? null
        : exercise.setup.leadingFootFor(nearSide!);
    final colors = CoachColors.of(context);
    final text = theme.textTheme;
    final front = exercise.cameraView == CameraView.front;
    final description = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          front ? 'Front view' : 'Side view',
          // Keep the label legible under the pause sheet scrim too.
          style: text.labelLarge?.copyWith(
            color: Color.lerp(colors.accent, theme.colorScheme.onSurface, .4),
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Text(_viewLabel(exercise.cameraView), style: text.titleLarge),
        const SizedBox(height: Spacing.s),
        if (nearSide case final side?)
          Text('${_cap(side.name)} side faces the phone', style: text.bodyLarge)
        else if (coachedSide case final side?)
          Text('Coaching your ${side.name} side', style: text.bodyLarge),
        if (leading != null)
          Text('${_cap(leading.name)} foot in front', style: text.bodyLarge),
        Text(
          front
              ? 'Leave room above your raised hands and keep your knees in view.'
              : 'Keep both feet in view.',
          style: text.bodyLarge,
        ),
      ],
    );
    final body = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurface,
    );
    return NotePage(
      appBarTitle: exercise.name,
      heading: 'Set up',
      action: PrimaryButton(label: "I'm set up", onPressed: onStart),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final stacked =
                width <
                104 +
                    Spacing.l +
                    MediaQuery.textScalerOf(context).scale(16) * 9;
            final art = SizedBox(
              width: stacked ? 104 : (width * .39).clamp(104, 140),
              child: SetupIllustration(nearSide: nearSide),
            );
            return stacked
                ? Column(
                    children: [
                      art,
                      const SizedBox(height: Spacing.m),
                      description,
                    ],
                  )
                : Row(
                    children: [
                      art,
                      const SizedBox(width: Spacing.l),
                      Expanded(child: description),
                    ],
                  );
          },
        ),
        const SizedBox(height: Spacing.l),
        Row(
          children: [
            Icon(Icons.stay_current_portrait, color: colors.accent),
            const SizedBox(width: Spacing.s),
            Expanded(
              child: Text(
                'Phone upright, front camera',
                style: text.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.s),
        for (final (i, step) in exercise.setup.stepsFor(nearSide).indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.s),
            child: Text('${i + 1}. $step', style: body),
          ),
        const SizedBox(height: Spacing.s),
        Text(
          'Counting starts by itself once the camera can see '
          'you. Nothing from the camera is saved or sent.',
          // Privacy text: full contrast (visual spec principle 5).
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
      ],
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
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    return NotePage(
      appBarTitle: exercise.name,
      heading: 'Camera access is off',
      action: PrimaryButton(label: 'Try again', onPressed: onRetry),
      children: [
        const NoteText(
          'Coaching needs the camera to see your movement. Frames are '
          'processed on this phone and never saved or sent.',
        ),
        const NoteSectionHeading('To turn it on:'),
        NoteRow(
          textKey: const Key('camera-denied-steps'),
          icon: Icons.settings_outlined,
          text: isIOS
              ? '1. Open the Settings app.\n'
                    '2. Scroll down and tap Formly.\n'
                    '3. Turn on Camera.\n'
                    '4. Come back here and tap Try again.'
              : '1. Open the Settings app.\n'
                    '2. Tap Apps, then Formly, then '
                    'Permissions.\n'
                    '3. Tap Camera and allow it.\n'
                    '4. Come back here and tap Try again.',
        ),
      ],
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
    this.onPause,
  });

  final CoachingState state;
  final CoachingController controller;
  final CoachingArgs args;
  final int totalSets;
  final VoidCallback? onPause;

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
      if (state.coachedSide case final side?) '${_cap(side.name)} side',
      if (totalSets > 1) 'Set ${args.setNumber} of $totalSets',
    ].join(' · ');
    final topBar = LiveTopBar(
      onStop: controller.finish,
      onPause: onPause,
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
                  TargetGuideLayer(
                    guide: controller.targetOverlay,
                    frame: controller.latestFrame,
                    hits: controller.targetHits,
                    mirrorDisplay: controller.previewMirrored,
                    nearSide: nearSide,
                    color: colors.overlayLine,
                    reachedColor: colors.overlayReached,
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
      ).withWeight(FontWeight.w600),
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
    final coached = _cap(state.coachedSide!.name);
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

/// R6: the change-over between the two coached sides of a set. The camera
/// is off. It says which side comes next and, in a side view, to turn
/// round (the turn card); after [CoachingUi.switchSideFor], or on Start
/// now, [onStart] turns the camera on for that side, and counting waits
/// for the framing check, as for the first side. The countdown waits while
/// the run is [paused] or the app is not in front.
class _SwitchSideStep extends StatefulWidget {
  const _SwitchSideStep({
    required this.exercise,
    required this.state,
    required this.onStart,
    this.paused = false,
  });

  final ExerciseDefinition exercise;
  final CoachingState state;
  final VoidCallback onStart;
  final bool paused;

  @override
  State<_SwitchSideStep> createState() => _SwitchSideStepState();
}

class _SwitchSideStepState extends State<_SwitchSideStep> {
  late int _left = CoachingUi.switchSideFor.inSeconds;
  late final Timer _timer;
  var _done = false;

  bool get _waiting => switch (WidgetsBinding.instance.lifecycleState) {
    // Null before the platform has reported a state: in front.
    null || AppLifecycleState.resumed => widget.paused,
    _ => true,
  };

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _waiting) return;
      setState(() => _left--);
      if (_left <= 0) _start();
    });
  }

  void _start() {
    if (_done || !mounted || widget.paused) return;
    _done = true;
    _timer.cancel();
    widget.onStart();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final done = state.coachedSide!;
    final next = done.other;
    final summary = state.summary!;
    return NotePage(
      appBarTitle: widget.exercise.name,
      heading: 'Switch to your ${next.name} side',
      action: PrimaryButton(
        key: const Key('switch-side-start'),
        label: 'Start now',
        onPressed: _start,
      ),
      children: [
        NoteRow(
          icon: Icons.check,
          text: '${_cap(done.name)} side done: ${_resultText(summary)}',
          textKey: const Key('switch-side-result'),
        ),
        if (widget.exercise.needsNearSide)
          NoteRow(
            icon: Icons.switch_left,
            text: 'Turn round so your ${next.name} side faces the phone',
            textKey: const Key('switch-side-turn'),
            emphasis: true,
          ),
        NoteRow(
          icon: Icons.videocam_outlined,
          text:
              'The camera turns on in $_left s. Counting starts once it '
              'can see you.',
          textKey: const Key('switch-side-countdown'),
        ),
      ],
    );
  }
}

/// The set summary's heading for a set coached on both sides (R6), left
/// first: "10 reps each side" or "Held for 0:30 each side" when they are
/// the same, otherwise "Left 10 · Right 8" or "Left 0:30 · Right 0:25".
/// One line, so the summary still fits without scrolling.
String twoSidesText(ExerciseSummary left, ExerciseSummary right) {
  String value(ExerciseSummary s) =>
      s.isHold ? _clock(s.held.inSeconds) : '${s.repCount}';
  if (value(left) == value(right)) {
    return left.isHold
        ? 'Held for ${value(left)} each side'
        : '${_resultText(left)} each side';
  }
  return 'Left ${value(left)} · Right ${value(right)}';
}

/// The set summary's heading for a set stopped before anything was done.
String emptySetText({required bool isHold}) =>
    isHold ? 'Stopped before the hold' : 'Stopped before the first rep';

/// Under [emptySetText]: the set is not kept in History.
const emptySetNote = 'Nothing was counted, so this set is not saved.';

/// "10 reps", "1 rep" or "held for 0:30".
String _resultText(ExerciseSummary s) => s.isHold
    ? 'held for ${_clock(s.held.inSeconds)}'
    : '${s.repCount} ${s.repCount == 1 ? 'rep' : 'reps'}';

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

/// FC-7: the set summary (M9). Reps (or hold time); the self-reported other
/// side of a per-side exercise (D29); for a set coached on both sides
/// (R6), each side's count and rep row, under the side's name; the rep
/// row (D44): one marker per rep
/// saying whether it had a form cue, "N of M reps without a form cue" and
/// the cued reps with their history labels; then the cues given. Before
/// another set, the most frequent cue appears near the top as a reminder.
/// After the last set only: the pain note.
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
    required this.tracked,
    required this.onDone,
    this.previousSet,
    this.setNumber = 1,
    this.totalSets = 1,
    this.saveFailed = false,
    this.lastSetLabel = 'Done',
    this.rest,
  });

  final ExerciseDefinition exercise;
  final CoachingState state;
  final TrackedSet tracked;
  final TrackedSet? previousSet;
  final VoidCallback onDone;

  /// The rest running on this summary (D58): its time left, its total and
  /// what starts when it ends. The button then starts that now.
  final ({Duration left, Duration total, String text})? rest;
  final int setNumber;
  final int totalSets;
  final bool saveFailed;
  final String lastSetLabel;

  bool get _last => setNumber >= totalSets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = state.summary!;
    // R6: both coached sides, first side first; otherwise just this set.
    final sides = switch ((state.firstSideSummary, state.coachedSide)) {
      (final first?, final side?) => [(side.other, first), (side, summary)],
      _ => [(null, summary)],
    };
    // A set without sides stopped before anything was done: not stored
    // (developer's decision, 10 Dec), and the summary says so.
    final nothingDone = state.coachedSide == null && summary.nothingDone;
    final byRule = <String, int>{};
    for (final (_, s) in sides) {
      for (final MapEntry(:key, :value) in s.flaggedRepsByRule.entries) {
        byRule[key] = (byRule[key] ?? 0) + value;
      }
    }
    final cuesByRule = {
      for (final rule in exercise.rules)
        if (exercise.cues[rule.cueId] case final cue?
            when cue.trim().isNotEmpty)
          rule.id: cue,
    };
    final focusByRule = {
      if (!_last || previousSet != null)
        for (final rule in exercise.rules)
          rule.id: ?focusCueText(exercise, rule),
    };
    final reminder = _last ? null : nextSetCue(focusByRule, tracked);
    final comparisons = compareSets(previousSet, tracked, focusByRule);
    final otherCues = byRule.entries.where(
      (entry) => reminder == null || focusByRule[entry.key] != reminder.cue,
    );
    List<Widget> repRow(Side? side, ExerciseSummary s) {
      final row = RepRow.of(
        s.reps,
        (ruleId) => exercise.historyLabels[ruleId] ?? fallbackHistoryLabel,
      );
      if (s.isHold || row.total == 0) return const [];
      final suffix = side == null ? '' : '-${side.name}';
      return [
        const SizedBox(height: Spacing.l),
        if (side != null)
          Semantics(
            header: true,
            child: Text(
              '${_cap(side.name)} side',
              key: Key('summary-side$suffix'),
              style: theme.textTheme.titleSmall,
            ),
          ),
        if (side != null) const SizedBox(height: Spacing.s),
        RepRowView(key: Key('rep-row$suffix'), row: row),
        const SizedBox(height: Spacing.m),
        Text(
          repRowTotalText(row),
          key: Key('rep-row-total$suffix'),
          style: theme.textTheme.titleMedium,
        ),
        for (final group in row.cued)
          Padding(
            padding: const EdgeInsets.only(top: Spacing.xs),
            child: Text(
              cuedRepsText(group),
              key: ValueKey('cued$suffix-${group.label}'),
              style: theme.textTheme.bodyLarge,
            ),
          ),
      ];
    }

    final scrollActions = actionsScrollWithContent(context);
    final rest = this.rest;
    final done = PrimaryButton(
      key: const Key('summary-done'),
      label: rest != null
          ? 'Start now'
          : _last
          ? lastSetLabel
          : 'Start set ${setNumber + 1}',
      onPressed: onDone,
    );
    final actions = rest == null
        ? done
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _SummaryRestRow(
                left: rest.left,
                total: rest.total,
                text: rest.text,
              ),
              const SizedBox(height: Spacing.m),
              done,
            ],
          );
    // System Back (Android) counts as Done, so the set is kept for every
    // exercise, as a per-side set already is from the moment its coached
    // side ends (D29). On iOS, canPop: false turns the edge swipe off here,
    // as on the other-side step, so Done is the way out. While a rest runs
    // here the set is already kept, and Back works as it did on the rest
    // screen: it leaves a single exercise, and pauses a routine (the
    // routine runner stops the pop).
    return PopScope(
      canPop: rest != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && rest == null) onDone();
      },
      child: Scaffold(
        appBar: AppBar(
          title: AppBarTitle(exercise.name),
          automaticallyImplyLeading: rest != null,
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
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ScreenHeading(
                        sides.length == 2
                            ? twoSidesText(sides[0].$2, sides[1].$2)
                            : nothingDone
                            ? emptySetText(isHold: summary.isHold)
                            : summary.isHold
                            ? 'Held for ${_clock(summary.held.inSeconds)}'
                            : '${summary.repCount} '
                                  '${summary.repCount == 1 ? 'rep' : 'reps'}',
                        key: const Key('summary-count'),
                        style: theme.textTheme.displaySmall,
                      ),
                      if (nothingDone)
                        Text(
                          emptySetNote,
                          key: const Key('summary-not-saved'),
                          style: theme.textTheme.bodyMedium,
                        ),
                      if (reminder != null) ...[
                        const SizedBox(height: Spacing.m),
                        SetCueReminder(
                          cue: reminder.cue,
                          occurrences: reminder.occurrences,
                        ),
                      ],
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
                      for (final (side, s) in sides) ...repRow(side, s),
                      if (otherCues.isNotEmpty) ...[
                        const SizedBox(height: Spacing.l),
                        Semantics(
                          header: true,
                          child: Text(
                            'Cues given',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        for (final MapEntry(key: id, value: n) in otherCues)
                          _CueGivenRow(
                            cue: cuesByRule[id] ?? id,
                            count: '$n ${n == 1 ? 'rep' : 'reps'}',
                            stacked: scrollActions,
                          ),
                      ],
                      if (_last) ...[
                        const SizedBox(height: Spacing.l),
                        const SafetyNote(
                          key: Key('pain-note'),
                          text: painNoteText,
                        ),
                      ],
                      if (comparisons.isNotEmpty) ...[
                        const SizedBox(height: Spacing.l),
                        SetComparison(
                          setNumber: setNumber,
                          comparisons: comparisons,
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
                        actions,
                      ],
                    ],
                  ),
                ),
                if (!scrollActions) ...[
                  const SizedBox(height: Spacing.m),
                  actions,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The rest running on a set's summary (D58): a small ring that empties as
/// the rest runs out, and what starts when it ends, e.g. "Set 2 of 3 starts
/// in 0:45". Screen readers hear the text, not every tick.
class _SummaryRestRow extends StatelessWidget {
  const _SummaryRestRow({
    required this.left,
    required this.total,
    required this.text,
  });

  final Duration left;
  final Duration total;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fraction = total.inMilliseconds <= 0
        ? 0.0
        : (left.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    return Semantics(
      key: const Key('summary-rest'),
      container: true,
      label: text,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(Spacing.m),
          decoration: BoxDecoration(
            color: CoachColors.of(context).accentTint,
            borderRadius: BorderRadius.circular(Radii.row),
          ),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 36,
                child: CircularProgressIndicator(
                  value: fraction,
                  strokeWidth: 5,
                  color: theme.colorScheme.primary,
                  backgroundColor: theme.colorScheme.surface,
                ),
              ),
              const SizedBox(width: Spacing.m),
              Expanded(
                child: Text(
                  text,
                  key: const Key('summary-rest-text'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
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
