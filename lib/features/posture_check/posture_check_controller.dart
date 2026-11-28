import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/pose/live_pose_source.dart';
import '../../platform/pose/pose_source.dart';
import '../../platform/speech/speaker.dart';
import '../coaching/coaching_providers.dart';
import '../history/history_providers.dart';
import '../history/user_data_store.dart';
import '../intake/programme_content.dart';
import '../onboarding/onboarding_controller.dart';

const postureCheckAsset = 'assets/programme/posture_check.json';

/// The posture check's content: setup steps, explanation, trend flag (D31).
final postureCheckContentProvider = FutureProvider<PostureCheckContent>(
  (ref) async => PostureCheckContent.parse(
    await ref.watch(assetReaderProvider)(postureCheckAsset),
  ),
);

/// Where posture checks are stored: the user data store, through its
/// interface only (D24).
final postureCheckRepositoryProvider = Provider<PostureCheckRepository>(
  (ref) => ref.watch(userDataStoreProvider),
);

/// Every stored posture check, oldest first (HE-1, HE-5).
final postureChecksProvider = FutureProvider<List<SavedPostureCheck>>(
  (ref) => ref.watch(postureCheckRepositoryProvider).postureChecks(),
);

enum PostureCheckStep {
  /// ON-3, once before the first camera permission request (D28).
  cameraPrivacy,

  /// Setup steps and the side choice (PP-1 style); camera off.
  setup,

  /// Camera on: countdowns and captures.
  live,

  /// The averaged check, compared with the user's own earlier checks.
  result,
}

enum PostureLiveStage {
  /// Waiting for the user to tap Try again after a retake.
  paused,

  /// Walking into place.
  countdown,

  /// Measuring for 3 seconds.
  capturing,
}

@immutable
class PostureCheckState {
  const PostureCheckState({
    this.step = PostureCheckStep.setup,
    this.nearSide = Side.left,
    this.stage = PostureLiveStage.countdown,
    this.secondsLeft = 0,
    this.capturesDone = 0,
    this.retake,
    this.cameraDenied = false,
    this.error,
    this.result,
    this.saveFailed = false,
  });

  final PostureCheckStep step;
  final Side nearSide;
  final PostureLiveStage stage;
  final int secondsLeft;

  /// Accepted captures in the running check.
  final int capturesDone;

  /// Why the last capture must be retaken, or `null`.
  final PostureRetakeReason? retake;
  final bool cameraDenied;
  final String? error;

  /// The finished check.
  final SavedPostureCheck? result;

  /// The finished check could not be stored.
  final bool saveFailed;

  PostureCheckState copyWith({
    PostureCheckStep? step,
    Side? nearSide,
    PostureLiveStage? stage,
    int? secondsLeft,
    int? capturesDone,
    PostureRetakeReason? Function()? retake,
    bool? cameraDenied,
    String? Function()? error,
    SavedPostureCheck? result,
    bool? saveFailed,
  }) => PostureCheckState(
    step: step ?? this.step,
    nearSide: nearSide ?? this.nearSide,
    stage: stage ?? this.stage,
    secondsLeft: secondsLeft ?? this.secondsLeft,
    capturesDone: capturesDone ?? this.capturesDone,
    retake: retake == null ? this.retake : retake(),
    cameraDenied: cameraDenied ?? this.cameraDenied,
    error: error == null ? this.error : error(),
    result: result ?? this.result,
    saveFailed: saveFailed ?? this.saveFailed,
  );
}

/// What the app says when a capture must be retaken.
String retakeText(PostureRetakeReason reason, Side side) => switch (reason) {
  PostureRetakeReason.phoneUpsideDown =>
    'Turn your phone so the camera is at the top.',
  PostureRetakeReason.notSideOn =>
    'That capture could not be measured. Stand side-on with your '
        '${side.name} side towards the phone, then try again.',
  PostureRetakeReason.notInPicture =>
    'The camera could not see you. Stand where it can see you from head '
        'to hips, then try again.',
};

final postureCheckControllerProvider =
    NotifierProvider.autoDispose<PostureCheckController, PostureCheckState>(
      PostureCheckController.new,
    );

/// The user-facing posture check (HE-5, D31): [captureCount] captures of 3
/// seconds, averaged, the user stepping out of the picture between them.
/// Frames are measured and discarded; only the averaged values are stored
/// (NF-4).
class PostureCheckController extends Notifier<PostureCheckState> {
  /// Captures averaged in one check (D31).
  static const captureCount = 3;

  /// Seconds to walk into place before each capture (the spike's choice,
  /// a usability setting, not a threshold).
  static const countdownSeconds = 10;

  late PoseSource _source;
  late Speaker _speaker;
  StreamSubscription<PipelineEvent>? _sub;
  Timer? _timer;
  PostureCaptureRun? _run;
  final _results = <PostureCaptureResult>[];

  /// The latest smoothed frame, for the skeleton overlay.
  final ValueNotifier<PoseFrame?> latestFrame = ValueNotifier(null);

  bool get previewMirrored => _source.facing == CameraFacing.front;

  Widget buildPreview({Widget? overlay}) =>
      _source.buildPreview(overlay: overlay);

  @override
  PostureCheckState build() {
    _source = ref.read(poseSourceFactoryProvider)();
    _speaker = ref.read(speakerFactoryProvider)();
    _sub = _source.events.listen(_onEvent);
    ref.onDispose(() {
      _timer?.cancel();
      unawaited(_sub?.cancel());
      unawaited(_source.dispose());
      unawaited(_speaker.dispose());
      latestFrame.dispose();
    });
    final privacySeen = ref
        .read(onboardingControllerProvider)
        .record
        .privacyAcknowledged;
    return PostureCheckState(
      step: privacySeen
          ? PostureCheckStep.setup
          : PostureCheckStep.cameraPrivacy,
    );
  }

  Future<void> acknowledgeCameraPrivacy() async {
    if (state.step != PostureCheckStep.cameraPrivacy) return;
    state = state.copyWith(step: PostureCheckStep.setup);
    await ref.read(onboardingControllerProvider.notifier).acknowledgePrivacy();
  }

  void setNearSide(Side side) {
    if (state.step != PostureCheckStep.setup) return;
    state = state.copyWith(nearSide: side);
  }

  /// Leaves setup: starts the front camera (D14) and the first countdown.
  Future<void> start() async {
    if (state.step != PostureCheckStep.setup) return;
    _results.clear();
    state = state.copyWith(step: PostureCheckStep.live, capturesDone: 0);
    if (await _startCamera()) {
      _countdown(
        'Posture check, $captureCount captures. Stand side-on with your '
        '${state.nearSide.name} side towards the phone, the way you normally '
        'stand.',
      );
    }
  }

  /// Tries the camera again after access was denied (ON-4).
  Future<void> retryCamera() async {
    if (state.step != PostureCheckStep.live || !state.cameraDenied) return;
    if (await _startCamera()) _countdown('Stand side-on to the phone.');
  }

  /// Starts the countdown again after a retake.
  void tryAgain() {
    if (state.step != PostureCheckStep.live ||
        state.stage != PostureLiveStage.paused) {
      return;
    }
    _countdown('Stand side-on to the phone.');
  }

  /// The app went to the background: stop the camera and drop the running
  /// capture; the check waits for Try again.
  Future<void> onInterrupted() async {
    if (state.step != PostureCheckStep.live) return;
    _timer?.cancel();
    _timer = null;
    _run = null;
    latestFrame.value = null;
    state = state.copyWith(stage: PostureLiveStage.paused);
    await _source.stop();
  }

  /// Back from the background: restart the camera. After a denial (the
  /// user may have just allowed the camera in Settings) the countdown
  /// starts again; otherwise the check waits for Try again.
  Future<void> onResumed() async {
    if (state.step != PostureCheckStep.live) return;
    final wasDenied = state.cameraDenied;
    if (!await _startCamera() || !ref.mounted) return;
    if (wasDenied) {
      _countdown('Stand side-on to the phone.');
    } else if (state.stage != PostureLiveStage.paused &&
        _timer == null &&
        _run == null) {
      // Resumed without an interruption first: never leave a dead end.
      state = state.copyWith(stage: PostureLiveStage.paused);
    }
  }

  Future<bool> _startCamera() async {
    try {
      await _source.start(CameraFacing.front, CaptureResolution.medium);
      if (ref.mounted) {
        state = state.copyWith(cameraDenied: false, error: () => null);
      }
      return true;
    } on CameraAccessDenied {
      if (ref.mounted) state = state.copyWith(cameraDenied: true);
      return false;
    } on Exception catch (e) {
      if (ref.mounted) {
        state = state.copyWith(
          error: () => 'The camera could not start.\n\n$e',
        );
      }
      return false;
    }
  }

  void _countdown(String prompt) {
    _timer?.cancel();
    state = state.copyWith(
      stage: PostureLiveStage.countdown,
      secondsLeft: countdownSeconds,
      retake: () => null,
    );
    unawaited(_speaker.say(prompt));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!ref.mounted || state.stage != PostureLiveStage.countdown) return;
    final left = state.secondsLeft - 1;
    if (left == 3) unawaited(_speaker.say('Hold still.'));
    if (left > 0) {
      state = state.copyWith(secondsLeft: left);
      return;
    }
    _timer?.cancel();
    _timer = null;
    _run = PostureCaptureRun(nearSide: state.nearSide);
    state = state.copyWith(secondsLeft: 0, stage: PostureLiveStage.capturing);
  }

  void _onEvent(PipelineEvent event) {
    if (event is! FrameProcessed || !ref.mounted) return;
    final run = _run;
    if (run == null) {
      // Between captures: show the skeleton, measure nothing.
      latestFrame.value = event.frame;
      return;
    }
    final done = run.add(event.capturedAt, event.frame);
    latestFrame.value = run.latestFrame;
    if (done) unawaited(_finishCapture(run));
  }

  Future<void> _finishCapture(PostureCaptureRun run) async {
    _run = null;
    switch (run.outcome()) {
      case PostureCaptureRetake(:final reason):
        state = state.copyWith(
          stage: PostureLiveStage.paused,
          retake: () => reason,
        );
        unawaited(_speaker.say(retakeText(reason, state.nearSide)));
      case PostureCaptureAccepted(:final result):
        _results.add(result);
        final done = _results.length;
        state = state.copyWith(capturesDone: done);
        if (done < captureCount) {
          _countdown(
            'Capture $done of $captureCount done. Step out of the picture, '
            'then come back and stand side-on.',
          );
          return;
        }
        await _complete();
    }
  }

  Future<void> _complete() async {
    final saved = SavedPostureCheck.fromCheck(
      PostureCheck(_results),
      checkedAt: ref.read(clockProvider)(),
      nearSide: state.nearSide,
    );
    // Every accepted capture has both measures, so this is never null.
    if (saved == null) return;
    latestFrame.value = null;
    final repository = ref.read(postureCheckRepositoryProvider);
    await _source.stop();
    var failed = false;
    try {
      await repository.savePostureCheck(saved);
    } on Object {
      failed = true;
    }
    if (!ref.mounted) return;
    ref.invalidate(postureChecksProvider);
    state = state.copyWith(
      step: PostureCheckStep.result,
      result: saved,
      saveFailed: failed,
    );
    unawaited(_speaker.say('Check done.'));
  }
}
