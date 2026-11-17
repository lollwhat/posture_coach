import 'dart:async';
import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:coach_core/coach_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'frame_geometry.dart';
import 'mlkit_pose_converter.dart';
import 'pose_source.dart';

export 'frame_geometry.dart' show CameraFacing;

/// Camera capture size. Our own type so plugin types stay in `lib/platform/`.
enum CaptureResolution {
  /// 480x640 on iOS.
  medium,

  /// 720x1280 on iOS.
  high,
}

/// Something that happened in the live pose pipeline.
sealed class PipelineEvent {
  const PipelineEvent();
}

/// A camera frame arrived at [at] (stream-relative).
final class FrameDelivered extends PipelineEvent {
  const FrameDelivered(this.at);
  final Duration at;
}

/// A camera frame was dropped because the detector was still busy.
final class FrameDropped extends PipelineEvent {
  const FrameDropped();
}

/// The detector finished a frame at [at] after [latency]. [frame] is `null`
/// when no pose was found.
final class FrameProcessed extends PipelineEvent {
  const FrameProcessed({
    required this.at,
    required this.latency,
    required this.frame,
    required this.capturedAt,
    required this.imageWidth,
    required this.imageHeight,
  });
  final Duration at;
  final Duration latency;
  final PoseFrame? frame;

  /// When the camera frame arrived (stream-relative); equals
  /// `frame.timestamp` when a pose was found.
  final Duration capturedAt;

  /// Upright image size, known even when no pose was found.
  final int imageWidth;
  final int imageHeight;
}

/// Live camera frames run through ML Kit pose detection, emitted as
/// [PipelineEvent]s carrying [PoseFrame]s. No ML Kit or camera types leave
/// this class.
///
/// Frames that arrive while the detector is busy are **dropped**, never
/// queued, so latency cannot build up. Camera frames are held only for the
/// duration of one detector call and never stored or sent anywhere (NF-4).
class LivePoseSource implements PoseSource {
  LivePoseSource()
    : _detector = PoseDetector(
        options: PoseDetectorOptions(
          mode: PoseDetectionMode.stream,
          model: PoseDetectionModel.base,
        ),
      ) {
    _clock.start();
  }

  final PoseDetector _detector;
  final _events = StreamController<PipelineEvent>.broadcast();

  /// Monotonic across camera restarts, so event timestamps never go back.
  final _clock = Stopwatch();

  CameraController? _controller;
  CameraDescription? _camera;

  /// The controller the preview shows. Cleared, and a frame awaited, before
  /// a controller is disposed so the preview never builds a disposed one.
  final _previewController = ValueNotifier<CameraController?>(null);
  bool _busy = false;
  Future<void>? _inFlight;

  /// Bumped on every start/stop so frames from an old controller are ignored.
  int _generation = 0;

  @override
  Stream<PipelineEvent> get events => _events.stream;

  /// Current time on the clock that event timestamps use.
  Duration get now => _clock.elapsed;

  /// The facing of the running camera, or `null` if stopped.
  @override
  CameraFacing? get facing => switch (_camera) {
    final c? => _facingOf(c),
    null => null,
  };

  static CameraFacing _facingOf(CameraDescription c) =>
      c.lensDirection == CameraLensDirection.front
      ? CameraFacing.front
      : CameraFacing.back;

  /// Starts (or restarts) the camera facing [facing].
  ///
  /// The first start asks the person for camera access; the camera plugin
  /// shows the system prompt when the controller initialises.
  ///
  /// Throws [CameraAccessDenied] if access is denied or restricted, and
  /// [CameraException] if the camera is otherwise unavailable.
  @override
  Future<void> start(CameraFacing facing, CaptureResolution resolution) =>
      _serially(() => _startMappingErrors(facing, resolution));

  /// Camera starts and stops run one at a time, in call order. Without
  /// this, a stop and restart arriving while a start is still waiting (the
  /// first start waits on the iOS permission prompt, which makes the app
  /// inactive and then resumed) overlapped it: the first start disposed its
  /// controller while the second was opening the same camera, which left a
  /// preview with no frames.
  Future<void> _queue = Future.value();

  Future<void> _serially(Future<void> Function() op) {
    final next = _queue.then((_) => op());
    // A failed operation must not block the ones after it.
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _startMappingErrors(
    CameraFacing facing,
    CaptureResolution resolution,
  ) async {
    try {
      await _start(facing, resolution);
    } on CameraException catch (e) {
      if (_accessDeniedCodes.contains(e.code)) {
        throw CameraAccessDenied('${e.code}: ${e.description}');
      }
      rethrow;
    }
  }

  /// The camera plugin's error codes for denied or restricted access, on
  /// iOS and Android.
  static const _accessDeniedCodes = {
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
    'cameraPermission',
  };

  Future<void> _start(CameraFacing facing, CaptureResolution resolution) async {
    await _stop();
    // Claim a new generation; frames from an older controller are ignored.
    // (Starts and stops are serial, so the check below is only a guard.)
    final generation = ++_generation;
    final cameras = await availableCameras();
    final wanted = facing == CameraFacing.front
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    final camera = cameras.firstWhere(
      (c) => c.lensDirection == wanted,
      orElse: () => throw CameraException('noCamera', 'No $facing camera'),
    );
    final controller = CameraController(
      camera,
      switch (resolution) {
        CaptureResolution.medium => ResolutionPreset.medium,
        CaptureResolution.high => ResolutionPreset.high,
      },
      enableAudio: false,
      imageFormatGroup: Platform.isIOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.nv21,
    );
    try {
      await controller.initialize();
      // Keep buffers upright regardless of how the phone is tilted; see
      // FrameGeometry.
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
    } on Object {
      // E.g. access denied: release the half-made controller.
      await controller.dispose();
      rethrow;
    }
    if (generation != _generation) {
      // stop() or another start() ran while we were initialising.
      await controller.dispose();
      return;
    }
    _controller = controller;
    _camera = camera;
    _previewController.value = controller;
    await controller.startImageStream((image) => _onImage(image, generation));
  }

  /// Stops the camera and waits for any in-flight detection to finish.
  @override
  Future<void> stop() => _serially(_stop);

  Future<void> _stop() async {
    _generation++;
    final controller = _controller;
    _controller = null;
    _camera = null;
    if (controller != null) {
      _previewController.value = null;
      // No frames are produced while the app is backgrounded; don't wait.
      await WidgetsBinding.instance.endOfFrame.timeout(
        const Duration(milliseconds: 200),
        onTimeout: () {},
      );
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      // A failed detection must not block teardown.
      await _inFlight?.catchError((Object _) {});
      await controller.dispose();
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _detector.close();
    await _events.close();
    _previewController.dispose();
  }

  /// The live preview with [overlay] stacked exactly on top of it, sized to
  /// the preview's aspect ratio. Empty until started.
  @override
  Widget buildPreview({Widget? overlay}) =>
      ValueListenableBuilder<CameraController?>(
        valueListenable: _previewController,
        builder: (context, controller, _) =>
            controller == null || !controller.value.isInitialized
            ? const SizedBox.shrink()
            : CameraPreview(controller, child: overlay),
      );

  void _onImage(CameraImage image, int generation) {
    if (generation != _generation || _events.isClosed) return;
    _events.add(FrameDelivered(_clock.elapsed));
    if (_busy) {
      _events.add(const FrameDropped());
      return;
    }
    _busy = true;
    _inFlight = _process(image, generation, _clock.elapsed).whenComplete(() {
      _busy = false;
    });
  }

  Future<void> _process(
    CameraImage image,
    int generation,
    Duration capturedAt,
  ) async {
    final camera = _camera;
    if (camera == null) return;
    try {
      final geometry = FrameGeometry.forBuffer(
        isIOS: Platform.isIOS,
        facing: _facingOf(camera),
        sensorOrientation: camera.sensorOrientation,
        bufferWidth: image.width,
        bufferHeight: image.height,
      );
      final input = _toInputImage(image, geometry);
      if (input == null) return;
      final watch = Stopwatch()..start();
      final poses = await _detector.processImage(input);
      final latency = watch.elapsed;
      if (generation != _generation || _events.isClosed) return;
      _events.add(
        FrameProcessed(
          at: _clock.elapsed,
          latency: latency,
          capturedAt: capturedAt,
          imageWidth: geometry.uprightWidth,
          imageHeight: geometry.uprightHeight,
          frame: poses.isEmpty
              ? null
              : poseFrameFromMlKit(
                  poses.first,
                  timestamp: capturedAt,
                  geometry: geometry,
                ),
        ),
      );
    } on Object catch (e) {
      // One bad frame must not stop the stream; the next frame is retried.
      debugPrint('LivePoseSource: detection failed: $e');
    }
  }

  bool _warnedFormat = false;

  InputImage? _toInputImage(CameraImage image, FrameGeometry geometry) {
    final format = InputImageFormatValue.fromRawValue(image.format.raw as int);
    final rotation = InputImageRotationValue.fromRawValue(
      geometry.rotationDegrees,
    );
    final supported = Platform.isIOS
        ? format == InputImageFormat.bgra8888
        : format == InputImageFormat.nv21;
    // Both formats arrive as a single plane.
    if (!supported || rotation == null || image.planes.length != 1) {
      if (!_warnedFormat) {
        _warnedFormat = true;
        debugPrint(
          'LivePoseSource: unsupported frame format=${image.format.raw} '
          'planes=${image.planes.length} rotation=${geometry.rotationDegrees}',
        );
      }
      return null;
    }
    final plane = image.planes.single;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        // Buffer size, before rotation.
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format!,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }
}
