import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/platform/pose/live_pose_source.dart';
import 'package:posture_coach/platform/pose/pose_source.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

class FakePoseSource implements PoseSource {
  final _events = StreamController<PipelineEvent>.broadcast(sync: true);
  bool running = false;
  bool disposed = false;
  int starts = 0;

  /// Camera access is off for the app (ON-4).
  bool denyAccess = false;

  /// Emits one detector result at [at]; [frame] `null` means no pose.
  void emit(Duration at, PoseFrame? frame) {
    _events
      ..add(FrameDelivered(at))
      ..add(
        FrameProcessed(
          at: at,
          latency: const Duration(milliseconds: 20),
          frame: frame,
          capturedAt: at,
          imageWidth: 480,
          imageHeight: 640,
        ),
      );
  }

  @override
  Stream<PipelineEvent> get events => _events.stream;

  @override
  CameraFacing? get facing => running ? CameraFacing.front : null;

  @override
  Future<void> start(CameraFacing facing, CaptureResolution resolution) async {
    expect(facing, CameraFacing.front, reason: 'D14');
    if (denyAccess) throw const CameraAccessDenied('test');
    running = true;
    starts++;
  }

  @override
  Future<void> stop() async => running = false;

  @override
  Future<void> dispose() async {
    running = false;
    disposed = true;
    await _events.close();
  }

  @override
  Widget buildPreview({Widget? overlay}) =>
      SizedBox(width: 240, height: 320, child: overlay);
}

class FakeSpeaker implements Speaker {
  final said = <String>[];

  /// Texts said with `interrupt: false` (may be dropped by a real speaker
  /// while something else plays).
  final saidWithoutInterrupting = <String>[];

  @override
  Future<void> say(String text, {bool interrupt = true}) async {
    said.add(text);
    if (!interrupt) saidWithoutInterrupting.add(text);
  }

  @override
  Future<void> dispose() async {}
}
