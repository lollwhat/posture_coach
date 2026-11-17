import 'dart:async';
import 'dart:io' show Platform;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/widgets.dart';

import '../../../platform/pose/live_pose_source.dart';
import 'spike_setup.dart';

/// State for the pose spike screen: drives a [LivePoseSource] and keeps
/// aggregate metrics (a live 1-second window, plus a measurement session).
///
/// Only aggregates are kept and logged; landmark frames are shown and then
/// discarded (NF-4).
class PoseSpikeController extends ChangeNotifier {
  PoseSpikeController({LivePoseSource? source})
    : _source = source ?? LivePoseSource() {
    _sub = _source.events.listen(_onEvent);
  }

  final LivePoseSource _source;
  late final StreamSubscription<PipelineEvent> _sub;

  /// The latest detected frame, for the overlay and per-joint readout.
  /// `null` while no pose is detected.
  final ValueNotifier<PoseFrame?> latestFrame = ValueNotifier(null);

  CameraFacing facing = CameraFacing.front;
  CaptureResolution resolution = CaptureResolution.medium;
  SpikeSetup setup = SpikeSetup.splitSquatSide;

  /// Camera start error to show, if any.
  String? error;

  /// Whether the preview mirrors the image (front camera on both platforms).
  bool get previewMirrored => _source.facing == CameraFacing.front;

  /// The live preview with [overlay] aligned on top of it.
  Widget buildPreview({Widget? overlay}) =>
      _source.buildPreview(overlay: overlay);

  /// Metrics for the last whole second.
  PoseStreamSummary? live;
  PoseStreamStats _liveStats = PoseStreamStats(trackedJoints: const []);
  Duration? _liveWindowStart;

  _Measurement? _measurement;
  bool get measuring => _measurement != null;

  /// Seconds measured so far, refreshed once per second.
  int measuredSeconds = 0;

  /// Finished measurement reports, oldest first. Held in memory only so
  /// they survive a dropped debugger connection; lost when the app closes.
  final List<String> reports = [];

  /// While `true`, [start] does nothing: another screen owns the camera.
  bool suspended = false;

  Future<void> start() async {
    if (suspended) return;
    error = null;
    notifyListeners();
    try {
      await _source.start(facing, resolution);
    } on Exception catch (e) {
      error = '$e';
    }
    latestFrame.value = null;
    live = null;
    _liveStats = PoseStreamStats(trackedJoints: const []);
    _liveWindowStart = null;
    notifyListeners();
  }

  Future<void> pause() => _source.stop();

  Future<void> switchCamera() async {
    if (measuring) return;
    facing = facing == CameraFacing.front
        ? CameraFacing.back
        : CameraFacing.front;
    await start();
  }

  Future<void> setResolution(CaptureResolution value) async {
    if (measuring || value == resolution) return;
    resolution = value;
    await start();
  }

  void setSetup(SpikeSetup value) {
    if (measuring) return;
    setup = value;
    notifyListeners();
  }

  void startMeasuring() {
    if (measuring) return;
    _measurement = _Measurement(setup, facing, resolution);
    measuredSeconds = 0;
    notifyListeners();
  }

  /// Ends the measurement, logs its report and returns it.
  String? stopMeasuring() {
    final m = _measurement;
    if (m == null) return null;
    _measurement = null;
    final report = m.report();
    // Aggregates only (NF-4).
    for (final line in report.split('\n')) {
      debugPrint(line);
    }
    reports.add(report);
    notifyListeners();
    return report;
  }

  void _onEvent(PipelineEvent event) {
    _measurement?.add(event);
    _liveStats.addEvent(event);
    switch (event) {
      case FrameDelivered(:final at):
        final start = _liveWindowStart ??= at;
        if (at - start >= const Duration(seconds: 1)) {
          live = _liveStats.summary();
          _liveStats = PoseStreamStats(trackedJoints: const []);
          _liveWindowStart = at;
          if (_measurement case final m?) {
            measuredSeconds = m.elapsedSeconds;
          }
          notifyListeners();
        }
      case FrameProcessed(:final frame):
        latestFrame.value = frame;
      case FrameDropped():
    }
  }

  @override
  void dispose() {
    unawaited(_sub.cancel());
    unawaited(_source.dispose());
    latestFrame.dispose();
    super.dispose();
  }
}

extension on PoseStreamStats {
  void addEvent(PipelineEvent event) => switch (event) {
    FrameDelivered(:final at) => recordDelivered(at),
    FrameDropped() => recordDropped(),
    FrameProcessed(:final at, :final latency, :final frame) => recordProcessed(
      at: at,
      latency: latency,
      frame: frame,
    ),
  };
}

/// One measurement session: both sides together, and each side alone (in a
/// side view the far side is expected to be occluded).
class _Measurement {
  _Measurement(this.setup, this.facing, this.resolution)
    : all = PoseStreamStats(trackedJoints: setup.requiredJoints),
      left = PoseStreamStats(
        trackedJoints: setup.requiredJoints.where(
          (j) => j.name.startsWith('left'),
        ),
      ),
      right = PoseStreamStats(
        trackedJoints: setup.requiredJoints.where(
          (j) => j.name.startsWith('right'),
        ),
      );

  final SpikeSetup setup;
  final CameraFacing facing;
  final CaptureResolution resolution;
  final PoseStreamStats all;
  final PoseStreamStats left;
  final PoseStreamStats right;
  Duration? _first;
  Duration? _last;

  int get elapsedSeconds =>
      (_first == null || _last == null) ? 0 : (_last! - _first!).inSeconds;

  /// Upright image size of the first frame with a pose, for the report.
  String _image = '-';

  void add(PipelineEvent event) {
    if (event case FrameProcessed(frame: final f?) when _image == '-') {
      _image = '${f.imageWidth}x${f.imageHeight}';
    }
    if (event case FrameDelivered(:final at)) {
      _first ??= at;
      _last = at;
    }
    all.addEvent(event);
    left.addEvent(event);
    right.addEvent(event);
  }

  String report() {
    const levels = [0.5, 0.7, 0.8, 0.9];
    String side(PoseStreamStats s) => levels
        .map(
          (l) =>
              '${((s.summary().allTrackedFractionAtLeast(l) ?? 0) * 100).round()}%',
        )
        .join(' / ');
    return [
      '=== POSE_SPIKE_REPORT ===',
      'setup: ${setup.name} camera: ${facing.name} '
          'resolution: ${resolution.name} image: $_image',
      'os: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      all.summary().toReport(levels: levels).trimRight(),
      '  ALL left side: ${side(left)}',
      '  ALL right side: ${side(right)}',
      '=== END ===',
    ].join('\n');
  }
}
