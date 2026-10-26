import 'dart:async';
import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../platform/device/device_description.dart';
import '../../platform/pose/live_pose_source.dart';
import '../../platform/speech/speaker.dart';
import '../../platform/storage/fixture_file_store.dart';

/// Where a fixture recording is up to.
enum RecordingPhase { idle, countdown, recording, review }

/// Loads every recording script bundled under `assets/recording_scripts/`.
Future<List<RecordingScript>> loadRecordingScripts(AssetBundle bundle) async {
  final manifest = await AssetManifest.loadFromAssetBundle(bundle);
  final paths =
      manifest
          .listAssets()
          .where(
            (p) =>
                p.startsWith('assets/recording_scripts/') &&
                p.endsWith('.json'),
          )
          .toList()
        ..sort();
  return [
    for (final p in paths)
      RecordingScript.fromJson(
        jsonDecode(await bundle.loadString(p)) as Map<String, Object?>,
      ),
  ];
}

/// Drives the recording mode (D10): countdown, raw landmark capture into a
/// [FixtureRecorder], rep markers, auto-stop, and saving a [PoseFixture].
///
/// Only reachable in builds made with `RECORDING_MODE=true`. Landmarks are
/// recorded as the adapter produced them, before any smoothing. No images
/// or video are kept and nothing is sent anywhere.
class RecordingController extends ChangeNotifier {
  RecordingController({
    LivePoseSource? source,
    Speaker? speaker,
    FixtureFileStore? store,
  }) : _source = source ?? LivePoseSource(),
       _speaker = speaker ?? TtsSpeaker(),
       _store = store ?? FixtureFileStore() {
    _sub = _source.events.listen(_onEvent);
  }

  final LivePoseSource _source;
  final Speaker _speaker;
  final FixtureFileStore _store;
  late final StreamSubscription<PipelineEvent> _sub;

  static const countdownChoices = [5, 10, 15, 20];
  static const lengthChoices = [45, 60, 90, 120];

  /// The latest detected frame, for the overlay. `null` while no pose.
  final ValueNotifier<PoseFrame?> latestFrame = ValueNotifier(null);

  RecordingPhase phase = RecordingPhase.idle;
  List<RecordingScript> scripts = const [];
  RecordingScript? script;
  CameraFacing facing = CameraFacing.front;
  int countdownSeconds = 10;
  int lengthSeconds = 45;

  /// Seconds left in the countdown.
  int countdownLeft = 0;

  /// Time recorded so far.
  Duration elapsed = Duration.zero;

  /// Set when recording stopped because the app went to the background.
  bool interrupted = false;

  String? error;

  /// Fixtures saved on this device, shown so the user knows saves worked.
  int savedCount = 0;

  /// File name of the last saved fixture.
  String? lastSaved;

  FixtureRecorder? _recorder;
  FixtureRecorder? get recorder => _recorder;
  DateTime? _recordedAt;
  Timer? _timer;

  bool get previewMirrored => _source.facing == CameraFacing.front;

  Widget buildPreview({Widget? overlay}) =>
      _source.buildPreview(overlay: overlay);

  Future<void> init(AssetBundle bundle) async {
    try {
      scripts = await loadRecordingScripts(bundle);
      script = scripts.firstOrNull;
      savedCount = await _store.count();
    } on Object catch (e) {
      error = 'Could not load scripts: $e';
    }
    await startCamera();
  }

  Future<void> startCamera() async {
    error = null;
    try {
      await _source.start(facing, CaptureResolution.medium);
    } on Exception catch (e) {
      error = '$e';
    }
    latestFrame.value = null;
    notifyListeners();
  }

  Future<void> pauseCamera() => _source.stop();

  Future<void> switchCamera() async {
    if (phase != RecordingPhase.idle) return;
    facing = facing == CameraFacing.front
        ? CameraFacing.back
        : CameraFacing.front;
    await startCamera();
  }

  void configure({RecordingScript? script, int? countdown, int? length}) {
    if (phase != RecordingPhase.idle) return;
    this.script = script ?? this.script;
    countdownSeconds = countdown ?? countdownSeconds;
    lengthSeconds = length ?? lengthSeconds;
    notifyListeners();
  }

  /// Starts the countdown; recording begins when it reaches zero.
  void arm() {
    if (phase != RecordingPhase.idle || script == null) return;
    phase = RecordingPhase.countdown;
    countdownLeft = countdownSeconds;
    interrupted = false;
    unawaited(_speaker.say('Recording in $countdownSeconds seconds'));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    notifyListeners();
  }

  void _tick() {
    countdownLeft--;
    if (countdownLeft > 0) {
      if (countdownLeft <= 3) unawaited(_speaker.say('$countdownLeft'));
      notifyListeners();
      return;
    }
    _timer?.cancel();
    _recordedAt = DateTime.now().toUtc();
    _recorder = FixtureRecorder(startedAt: _source.now);
    elapsed = Duration.zero;
    phase = RecordingPhase.recording;
    unawaited(_speaker.say('Go'));
    // Refreshes the timer and stops even if no frames arrive.
    _timer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _checkTime(_source.now),
    );
    notifyListeners();
  }

  void _checkTime(Duration now) {
    final r = _recorder;
    if (phase != RecordingPhase.recording || r == null) return;
    elapsed = now - r.startedAt;
    if (elapsed >= Duration(seconds: lengthSeconds)) {
      stop();
    } else {
      notifyListeners();
    }
  }

  /// Records a rep marker now.
  void mark() {
    if (phase != RecordingPhase.recording) return;
    _recorder?.mark(_source.now);
    unawaited(HapticFeedback.mediumImpact());
    notifyListeners();
  }

  /// Ends the countdown or the recording. A recording goes to review.
  void stop({bool interrupted = false}) {
    _timer?.cancel();
    switch (phase) {
      case RecordingPhase.countdown:
        phase = RecordingPhase.idle;
      case RecordingPhase.recording:
        final r = _recorder!..stop(_source.now);
        elapsed = r.frames.isEmpty ? Duration.zero : r.frames.last.timestamp;
        this.interrupted = interrupted;
        phase = RecordingPhase.review;
        unawaited(_speaker.say('Stop. Recording finished.'));
      case RecordingPhase.idle || RecordingPhase.review:
        return;
    }
    notifyListeners();
  }

  void discard() {
    _recorder = null;
    phase = RecordingPhase.idle;
    notifyListeners();
  }

  /// Saves the reviewed recording. Returns the file name, or throws
  /// [FormatException] if the subject or data is invalid.
  Future<String> save({required String subject, required String notes}) async {
    final r = _recorder;
    final s = script;
    if (phase != RecordingPhase.review || r == null || s == null) {
      throw StateError('Nothing to save');
    }
    if (r.imageWidth == null || r.imageHeight == null) {
      throw const FormatException('No frames were recorded');
    }
    final device = await describeDevice();
    final camera = facing == CameraFacing.front
        ? FixtureCamera.front
        : FixtureCamera.rear;
    final fixture = PoseFixture(
      header: FixtureHeader(
        exercise: s.exercise,
        cameraView: s.cameraView,
        camera: camera,
        device: device.device,
        os: device.os,
        recordedAt: _recordedAt!,
        subject: subject,
        imageWidth: r.imageWidth!,
        imageHeight: r.imageHeight!,
        notes: [
          if (interrupted) 'Stopped early: app went to the background.',
          notes.trim(),
        ].where((n) => n.isNotEmpty).join(' '),
      ),
      labels: FixtureLabels(script: s, markers: r.markers),
      frames: r.frames,
    );
    final stamp = _recordedAt!
        .toIso8601String()
        .replaceAll(RegExp(r'[-:]'), '')
        .split('.')
        .first;
    final name = '${s.id}_${camera.name}_${subject}_${stamp}Z';
    await _store.save(fixture, name);
    savedCount = await _store.count();
    lastSaved = '$name.json';
    discard();
    return lastSaved!;
  }

  void _onEvent(PipelineEvent event) {
    if (event case FrameProcessed(
      :final frame,
      :final capturedAt,
      :final imageWidth,
      :final imageHeight,
    )) {
      latestFrame.value = frame;
      // Frames still in the detector at stop arrive during review; the
      // recorder keeps those captured before the stop time.
      final r = _recorder;
      if (r == null ||
          (phase != RecordingPhase.recording &&
              phase != RecordingPhase.review)) {
        return;
      }
      final before = r.frameCount;
      try {
        r.addFrame(
          capturedAt: capturedAt,
          frame: frame,
          imageWidth: imageWidth,
          imageHeight: imageHeight,
        );
      } on StateError catch (e) {
        error = 'Recording discarded: ${e.message}';
        _timer?.cancel();
        discard();
        return;
      }
      if (phase == RecordingPhase.review) {
        // Only late in-flight frames change anything during review.
        if (r.frameCount != before) {
          elapsed = r.frames.last.timestamp;
          notifyListeners();
        }
      } else {
        _checkTime(capturedAt);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_sub.cancel());
    unawaited(_source.dispose());
    unawaited(_speaker.dispose());
    latestFrame.dispose();
    super.dispose();
  }
}
