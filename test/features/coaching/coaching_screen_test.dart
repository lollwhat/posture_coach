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
import 'package:posture_coach/features/coaching/debug_thresholds.dart';
import 'package:posture_coach/platform/pose/live_pose_source.dart';
import 'package:posture_coach/platform/pose/pose_source.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

class FakePoseSource implements PoseSource {
  final _events = StreamController<PipelineEvent>.broadcast(sync: true);
  bool running = false;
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
    await _events.close();
  }

  @override
  Widget buildPreview({Widget? overlay}) =>
      SizedBox(width: 240, height: 320, child: overlay);
}

class FakeSpeaker implements Speaker {
  final said = <String>[];

  @override
  Future<void> say(String text) async => said.add(text);

  @override
  Future<void> dispose() async {}
}

void main() {
  final wallSlide = PoseFixture.decode(
    File(
      'packages/coach_core/test/fixtures/recorded/'
      'wall_slide_front_v1_front_developer_20261026T094037Z.json',
    ).readAsStringSync(),
  );

  PoseFrame at(PoseFrame f, Duration t) => PoseFrame(
    timestamp: t,
    imageWidth: f.imageWidth,
    imageHeight: f.imageHeight,
    landmarks: f.landmarks,
  );

  /// The recorded take as a live user would do it: standing still in the
  /// start position until "Start" is spoken, then the take. (In the take
  /// itself the first rep begins within the first second, before a live
  /// run would have started counting.)
  const leadIn = Duration(milliseconds: 1500);
  final liveTake = [
    for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40)
      at(wallSlide.frames.first, Duration(milliseconds: ms)),
    for (final f in wallSlide.frames) at(f, f.timestamp + leadIn),
  ];

  late FakePoseSource source;
  late FakeSpeaker speaker;

  Future<void> pumpScreen(
    WidgetTester tester, {
    String exerciseId = 'wall_slide',
    Side? nearSide,
    int? targetReps,
    int? targetHoldSeconds,
    Map<String, double> wallSlideThresholds = const {},
    ExerciseTable? table,
    bool denyAccess = false,
  }) async {
    source = FakePoseSource()..denyAccess = denyAccess;
    speaker = FakeSpeaker();
    // Asset futures cached by an earlier test never complete in this one.
    rootBundle.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          poseSourceFactoryProvider.overrideWithValue(() => source),
          speakerFactoryProvider.overrideWithValue(() => speaker),
          // Test-only thresholds, to exercise the cue path: every shipped
          // threshold is still null.
          if (table != null)
            exerciseTableProvider.overrideWith((ref) async => table),
          if (wallSlideThresholds.isNotEmpty)
            exerciseTableProvider.overrideWith(
              (ref) async => ExerciseTable(
                version: 'test',
                exercises: {
                  'wall_slide': ExerciseDefinition.fromJson(
                    applyDebugThresholds(
                      jsonDecode(
                            File(
                              'assets/exercises/wall_slide.json',
                            ).readAsStringSync(),
                          )
                          as Map<String, Object?>,
                      wallSlideThresholds,
                    ),
                  ),
                },
              ),
            ),
        ],
        child: MaterialApp(
          home: CoachingScreen(
            exerciseId: exerciseId,
            nearSide: nearSide,
            targetReps: targetReps,
            targetHoldSeconds: targetHoldSeconds,
          ),
        ),
      ),
    );
    // Asset loading needs real async.
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
  }

  Future<void> play(WidgetTester tester, Iterable<PoseFrame> frames) async {
    for (final f in frames) {
      source.emit(f.timestamp, f);
    }
    await tester.pump();
  }

  testWidgets('setup step comes first, with the camera off (PP-1)', (
    tester,
  ) async {
    await pumpScreen(tester);
    expect(find.text('Wall slide'), findsOneWidget);
    expect(find.text('Face the phone'), findsOneWidget);
    expect(find.text('Phone upright, front camera'), findsOneWidget);
    expect(source.running, isFalse);
  });

  testWidgets('split squat setup states the near side and the leading foot '
      '(PP-1, D15)', (tester) async {
    await pumpScreen(tester, exerciseId: 'split_squat', nearSide: Side.left);
    expect(find.text('Stand side-on to the phone'), findsOneWidget);
    expect(find.text('Left side faces the phone'), findsOneWidget);
    expect(find.text('Left foot in front'), findsOneWidget);
  });

  testWidgets('without a near side, split squat uses the side its data '
      'names: left side to the phone, left foot forward (D15)', (tester) async {
    await pumpScreen(tester, exerciseId: 'split_squat');
    expect(find.text('Left side faces the phone'), findsOneWidget);
    expect(find.text('Left foot in front'), findsOneWidget);
    expect(find.textContaining('left side facing the phone'), findsOneWidget);
  });

  group('camera access (ON-4)', () {
    testWidgets('is not asked for on the setup step', (tester) async {
      await pumpScreen(tester);
      expect(source.starts, 0);
    });

    testWidgets('a denial shows how to turn it on, without crashing, and '
        'Try again starts coaching once it is allowed', (tester) async {
      await pumpScreen(tester, denyAccess: true);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Camera access is off'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('camera-denied-steps'))).data,
        contains('Settings'),
      );
      expect(source.running, isFalse);
      expect(speaker.said, isEmpty);

      // Still denied: the same help, no crash.
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.text('Camera access is off'), findsOneWidget);

      source.denyAccess = false;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.text('Camera access is off'), findsNothing);
      expect(source.running, isTrue);
      expect(find.text('Getting ready'), findsOneWidget);
      expect(
        speaker.said,
        contains('Get into position. I will start when I can see you.'),
      );
    });

    testWidgets('coming back from Settings tries again by itself', (
      tester,
    ) async {
      await pumpScreen(tester, denyAccess: true);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      expect(find.text('Camera access is off'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      source.denyAccess = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(source.running, isTrue);
      expect(find.text('Getting ready'), findsOneWidget);
    });
  });

  testWidgets('does not start while no pose is seen (PP-2)', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    expect(source.running, isTrue);
    for (var ms = 0; ms < 3000; ms += 40) {
      source.emit(Duration(milliseconds: ms), null);
    }
    await tester.pump();
    expect(find.text('Getting ready'), findsOneWidget);
    expect(find.textContaining('Move so the camera'), findsOneWidget);
    expect(speaker.said, isNot(contains('Start')));
  });

  testWidgets('counts the recorded wall slide take live and shows the '
      'summary (FC-6, FC-7)', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await play(tester, liveTake);
    final expected = wallSlide.labels.script.expectedRepCount;
    expect(speaker.said, contains('Start'));
    expect(
      tester.widget<Text>(find.byKey(const Key('count'))).data,
      '$expected',
    );
    // No shipped rule has a threshold, so nothing but prompts and counts
    // is spoken.
    expect(
      speaker.said.toSet().difference({
        'Get into position. I will start when I can see you.',
        'Start',
        for (var i = 1; i <= expected; i++) '$i',
      }),
      isEmpty,
    );

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(source.running, isFalse);
    expect(find.text('$expected reps'), findsOneWidget);
    expect(find.text('No form cues were given.'), findsOneWidget);
  });

  testWidgets('pauses when the person leaves the frame and resumes when '
      'they are back (PP-5)', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    final frames = liveTake;
    final half = frames.length ~/ 2;
    await play(tester, frames.take(half));
    final before = tester.widget<Text>(find.byKey(const Key('count'))).data;
    final gapStart = frames[half - 1].timestamp;
    for (var ms = 40; ms <= 2500; ms += 40) {
      source.emit(gapStart + Duration(milliseconds: ms), null);
    }
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    expect(speaker.said.last, startsWith('Paused.'));
    expect(tester.widget<Text>(find.byKey(const Key('count'))).data, before);

    // Back in frame, three seconds later on the clock.
    const shift = Duration(seconds: 3);
    await play(tester, [
      for (final f in frames.skip(half)) at(f, f.timestamp + shift),
    ]);
    expect(speaker.said, contains('Carry on'));
    expect(find.text('Paused'), findsNothing);
  });

  testWidgets('a fired rule shows and speaks its cue, one at a time, and '
      'flags the rep in the summary (FC-4, FC-5, FC-7)', (tester) async {
    // A range no rep reaches, so the per-rep range rule fires on every rep.
    await pumpScreen(tester, wallSlideThresholds: {'partial_range': 100});
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    const cue = 'Slide your arms a little higher, if it feels comfortable.';

    // Up to just after the first rep completes.
    final firstRepEnd = liveTake.indexWhere(
      (f) => f.timestamp >= leadIn + const Duration(milliseconds: 2750),
    );
    await play(tester, liveTake.take(firstRepEnd));
    expect(tester.widget<Text>(find.byKey(const Key('count'))).data, '1');
    expect(speaker.said.last, cue);
    expect(find.text(cue), findsOneWidget);

    // The cue leaves the screen again before the next rep ends.
    final later = liveTake.indexWhere(
      (f) => f.timestamp >= leadIn + const Duration(milliseconds: 5400),
    );
    await play(tester, liveTake.skip(firstRepEnd).take(later - firstRepEnd));
    expect(find.text(cue), findsNothing);

    await play(tester, liveTake.skip(later));
    final expected = wallSlide.labels.script.expectedRepCount;
    // Debug timing gives the rule a 5 s cool-down and reps take about 2 s,
    // so the cue is spoken for some reps only; every rep is still flagged.
    final spoken = speaker.said.where((s) => s == cue).length;
    expect(spoken, inInclusiveRange(2, expected - 1));
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(
      find.text('$expected of $expected reps had a form cue:'),
      findsOneWidget,
    );
    expect(find.text(cue), findsOneWidget);
    expect(find.text('$expected reps'), findsNWidgets(2));
  });

  testWidgets('backgrounding stops the camera and pauses; returning '
      'restarts it and keeps the reps (NF-13)', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    final half = liveTake.length ~/ 2;
    await play(tester, liveTake.take(half));
    final before = tester.widget<Text>(find.byKey(const Key('count'))).data;
    expect(before, isNot('0'));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    // (No frames are drawn while the app is in the background.)
    expect(source.running, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(source.running, isTrue);
    expect(source.starts, 2);
    // Still paused until the person is seen in frame again.
    expect(find.text('Paused'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('count'))).data, before);
  });

  testWidgets('ends by itself at the rep target', (tester) async {
    await pumpScreen(tester, targetReps: 3);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await play(tester, liveTake);
    await tester.pumpAndSettle();
    expect(find.text('3 reps'), findsOneWidget);
    expect(speaker.said.last, '3. Done.');
  });

  testWidgets('a hold ends by itself at the target time', (tester) async {
    // Test-only hold that the recorded wall slide frames are always "in
    // position" for; it checks the timing path, not a real exercise.
    final hold = ExerciseDefinition.fromJson({
      'id': 'demo_hold',
      'name': 'Demo hold',
      'cameraView': 'front',
      'movement': {
        'type': 'hold',
        'driver': {
          'type': 'verticalOffset',
          'points': ['shoulder', 'wrist'],
          'side': 'mean',
        },
        'inPositionWhen': 'greaterThan',
        'level': -100,
        'status': 'provisional',
        'source': 'test',
      },
    });
    await pumpScreen(
      tester,
      exerciseId: 'demo_hold',
      targetHoldSeconds: 3,
      table: ExerciseTable(version: 'test', exercises: {'demo_hold': hold}),
    );
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await play(tester, liveTake);
    await tester.pumpAndSettle();
    expect(find.text('Held for 0:03'), findsOneWidget);
    expect(speaker.said.last, 'Done.');
  });

  testWidgets('an unknown exercise shows an error, not a crash', (
    tester,
  ) async {
    await pumpScreen(tester, exerciseId: 'nope');
    expect(find.textContaining('Could not load'), findsOneWidget);
  });
}
