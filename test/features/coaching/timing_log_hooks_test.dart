import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/platform/pose/live_pose_source.dart';
import 'package:posture_coach/platform/pose/pose_source.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

/// The O2 timing hooks in the coaching path (NF-1, NF-2): what reaches the
/// timing log sink when one is set, and that nothing does when none is.
void main() {
  final wallSlide = PoseFixture.decode(
    File(
      'packages/coach_core/test/fixtures/recorded/'
      'wall_slide_front_v1_front_developer_20261128T085543Z.json',
    ).readAsStringSync(),
  );
  PoseFrame at(PoseFrame f, Duration t) => PoseFrame(
    timestamp: t,
    imageWidth: f.imageWidth,
    imageHeight: f.imageHeight,
    landmarks: f.landmarks,
  );
  const leadIn = Duration(milliseconds: 1500);
  final liveTake = [
    for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40)
      at(wallSlide.frames.first, Duration(milliseconds: ms)),
    for (final f in wallSlide.frames) at(f, f.timestamp + leadIn),
  ];

  late _Source source;
  late _StartReportingSpeaker speaker;
  late List<(String, String)> saved;

  Future<void> pumpScreen(WidgetTester tester, {required bool sink}) async {
    source = _Source();
    speaker = _StartReportingSpeaker();
    saved = [];
    rootBundle.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          poseSourceFactoryProvider.overrideWithValue(() => source),
          speakerFactoryProvider.overrideWithValue(() => speaker),
          settingsRepositoryProvider.overrideWithValue(
            InMemorySettingsRepository(),
          ),
          initialOnboardingProvider.overrideWithValue(
            const OnboardingRecord(
              disclaimerAccepted: true,
              privacyAcknowledged: true,
            ),
          ),
          if (sink)
            timingLogSinkProvider.overrideWithValue(
              _FakeSink((name, json) => saved.add((name, json))),
            ),
        ],
        child: const MaterialApp(
          home: CoachingScreen(exerciseId: 'wall_slide', targetReps: 8),
        ),
      ),
    );
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
  }

  Future<void> coachTake(WidgetTester tester) async {
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    source.emitNoPose(Duration.zero);
    source.emitDropped();
    for (final f in liveTake) {
      source.emit(f.timestamp, f);
    }
    await tester.pumpAndSettle();
    expect(find.text('8 reps'), findsOneWidget);
    // Leaving the screen disposes the controller, which saves the log.
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('with a sink, one log per screen: the camera start, every '
      'count and cue with its engine start, and per-second frame counts', (
    tester,
  ) async {
    await pumpScreen(tester, sink: true);
    await coachTake(tester);

    final (name, json) = saved.single;
    expect(name, startsWith('timing_wall_slide_'));
    final log = TimingLog.fromJson(jsonDecode(json) as Map<String, Object?>);
    expect(log.buildMode, 'debug');

    final camera = log.cameraStarts.single;
    expect(camera.trigger, 'setup');
    expect(camera.firstFrameAt, isNotNull);
    expect(camera.firstPoseAt, isNotNull);
    expect(camera.firstPoseAt! >= camera.firstFrameAt!, isTrue);

    // D34 on take 1: reps 1–6 counted, rep 7 corrected, rep 8 with
    // "8. Done." and the cue.
    expect(
      [for (final s in log.speech) (s.kind, s.rep, s.lastRep, s.text)],
      [
        for (var n = 1; n <= 6; n++)
          (
            SpeechKind.count,
            n,
            false,
            switch (n) {
              4 => '4. Halfway.',
              6 => '6. Two to go.',
              _ => '$n',
            },
          ),
        (
          SpeechKind.cue,
          7,
          false,
          'Wait, one elbow is lower. Keep them level.',
        ),
        (SpeechKind.cue, 8, true, 'Keep your elbows level. 8. Done.'),
      ],
    );
    for (final s in log.speech) {
      expect(s.startedAt, isNotNull, reason: s.text);
      expect(s.decisionToStart! >= Duration.zero, isTrue);
      expect(s.captureToStart! >= s.decisionToStart!, isTrue);
    }

    final frames = log.seconds;
    // Frames up to rep 8, where the set ends; one had no pose.
    final processed = frames.fold(0, (a, s) => a + s.processed);
    expect(processed, greaterThan(300));
    expect(processed, lessThan(liveTake.length));
    expect(frames.fold(0, (a, s) => a + s.withPose), processed - 1);
    expect(frames.fold(0, (a, s) => a + s.dropped), 1);
    expect(frames.any((s) => s.coaching), isTrue);
    // Aggregates only: no landmarks in the file (NF-4).
    expect(json, isNot(contains('landmarks')));
    expect(speaker.reporting, isFalse, reason: 'callback cleared on close');
  });

  testWidgets('without a sink (every normal build) nothing is recorded and '
      'the speaker is not asked for start reports', (tester) async {
    await pumpScreen(tester, sink: false);
    await coachTake(tester);
    expect(saved, isEmpty);
    expect(speaker.everReported, isFalse);
  });

  testWidgets('leaving before the camera starts saves no log', (tester) async {
    await pumpScreen(tester, sink: true);
    await tester.pumpWidget(const SizedBox());
    expect(saved, isEmpty);
  });
}

class _FakeSink implements TimingLogSink {
  _FakeSink(this.onSave);
  final void Function(String, String) onSave;

  @override
  Future<void> save(String fileName, String json) async =>
      onSave(fileName, json);
}

/// Reports every utterance as started at once, as the TTS engine's start
/// callback would.
class _StartReportingSpeaker implements Speaker, SpeechStartReporter {
  final said = <String>[];
  void Function(String)? _onStart;
  bool everReported = false;

  bool get reporting => _onStart != null;

  @override
  set onSpeechStart(void Function(String text)? callback) {
    if (callback != null) everReported = true;
    _onStart = callback;
  }

  @override
  Future<void> say(String text, {bool interrupt = true}) async {
    said.add(text);
    _onStart?.call(text);
  }

  @override
  Future<void> dispose() async {}
}

class _Source implements PoseSource {
  final _events = StreamController<PipelineEvent>.broadcast(sync: true);
  bool _running = false;

  void emit(Duration at, PoseFrame? frame) => _events
    ..add(FrameDelivered(at))
    ..add(
      FrameProcessed(
        at: at + const Duration(milliseconds: 25),
        latency: const Duration(milliseconds: 25),
        frame: frame,
        capturedAt: at,
        imageWidth: 480,
        imageHeight: 640,
      ),
    );

  void emitNoPose(Duration at) => emit(at, null);

  void emitDropped() => _events
    ..add(const FrameDelivered(Duration.zero))
    ..add(const FrameDropped());

  @override
  Stream<PipelineEvent> get events => _events.stream;

  @override
  CameraFacing? get facing => _running ? CameraFacing.front : null;

  @override
  Future<void> start(CameraFacing facing, CaptureResolution resolution) async =>
      _running = true;

  @override
  Future<void> stop() async => _running = false;

  @override
  Future<void> dispose() async {
    _running = false;
    await _events.close();
  }

  @override
  Widget buildPreview({Widget? overlay}) =>
      SizedBox(width: 240, height: 320, child: overlay);
}
