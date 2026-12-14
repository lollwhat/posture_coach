import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/widgets/cue_banner.dart';
import 'package:posture_coach/features/coaching/coaching_controller.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/coaching/debug_thresholds.dart';
import 'package:posture_coach/features/coaching/skeleton_painter.dart';
import 'package:posture_coach/features/coaching/target_guide_painter.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../../support/coaching_fakes.dart';

/// [text] inside the cue banner keyed [key] (M11 PR 2).
Finder inBanner(String key, String text) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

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

  /// [f] with y flipped in the image: the head below the hips, as from a
  /// phone held upside down. No upside-down take is committed, so the
  /// upside-down tests build their frames from the upright take (M1).
  PoseFrame flipY(PoseFrame f) => PoseFrame(
    timestamp: f.timestamp,
    imageWidth: f.imageWidth,
    imageHeight: f.imageHeight,
    landmarks: {
      for (final MapEntry(:key, :value) in f.landmarks.entries)
        key: Landmark(
          x: value.x,
          y: f.imageHeight - value.y,
          z: value.z,
          likelihood: value.likelihood,
        ),
    },
  );

  late FakePoseSource source;
  late FakeSpeaker speaker;
  late InMemorySettingsRepository settings;

  Future<void> pumpScreen(
    WidgetTester tester, {
    String exerciseId = 'wall_slide',
    Side? nearSide,
    int? targetReps,
    int? targetHoldSeconds,
    Map<String, double> wallSlideThresholds = const {},
    ExerciseTable? table,
    bool denyAccess = false,
    bool privacySeen = true,
    bool perSide = false,
    bool privacyMode = false,
    void Function(ExerciseSummary, Side)? onCoachedSideDone,
    void Function(SelfReportedSide)? onOtherSide,
    CoachingFinished? onFinished,
  }) async {
    source = FakePoseSource()..denyAccess = denyAccess;
    settings = InMemorySettingsRepository();
    if (privacyMode) await settings.savePrivacyMode(true);
    speaker = FakeSpeaker();
    // Asset futures cached by an earlier test never complete in this one.
    rootBundle.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          poseSourceFactoryProvider.overrideWithValue(() => source),
          speakerFactoryProvider.overrideWithValue(() => speaker),
          settingsRepositoryProvider.overrideWithValue(settings),
          initialOnboardingProvider.overrideWithValue(
            OnboardingRecord(
              disclaimerAccepted: true,
              privacyAcknowledged: privacySeen,
            ),
          ),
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
            perSide: perSide,
            onCoachedSideDone: onCoachedSideDone,
            onOtherSide: onOtherSide,
            onFinished: onFinished,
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

  Future<void> tapDone(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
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

    testWidgets('the camera-privacy explanation comes first, before camera '
        'access is asked for, and is stored once seen (ON-3, D28)', (
      tester,
    ) async {
      await pumpScreen(tester, privacySeen: false);
      expect(find.text('Your camera stays private'), findsOneWidget);
      expect(
        find.textContaining('never stored and never sent'),
        findsOneWidget,
      );
      expect(find.text("I'm set up"), findsNothing);
      expect(source.starts, 0);

      // Nothing but Continue gets past it.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CoachingScreen)),
      );
      await container
          .read(
            coachingControllerProvider((
              exerciseId: 'wall_slide',
              nearSide: null,
              targetReps: null,
              targetHoldSeconds: null,
              perSide: false,
              setNumber: 1,
              runKey: null,
            )).notifier,
          )
          .startLive();
      await tester.pump();
      expect(source.starts, 0);
      expect(find.text('Your camera stays private'), findsOneWidget);

      await tester.tap(find.byKey(const Key('camera-privacy-continue')));
      await tester.pump();
      expect(find.text("I'm set up"), findsOneWidget);
      expect(source.starts, 0);
      expect((await settings.loadOnboarding()).privacyAcknowledged, isTrue);
      expect(
        container.read(onboardingControllerProvider).record.privacyAcknowledged,
        isTrue,
      );

      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      expect(source.starts, 1);
    });

    testWidgets('once seen, the explanation is not shown again', (
      tester,
    ) async {
      await pumpScreen(tester);
      expect(find.text('Your camera stays private'), findsNothing);
      expect(find.text("I'm set up"), findsOneWidget);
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
    expect(speaker.said, contains('Move so the camera can see all of you.'));
    expect(speaker.said, isNot(contains('Start')));
  });

  testWidgets('stable missing arm landmarks get specific spoken guidance', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();

    final pose = liveTake.first;
    for (var ms = 0; ms <= 4000; ms += 40) {
      final timestamp = Duration(milliseconds: ms);
      // The arm is reliably missing only after the first two seconds.
      final frame = ms < 2000
          ? null
          : PoseFrame(
              timestamp: timestamp,
              imageWidth: pose.imageWidth,
              imageHeight: pose.imageHeight,
              landmarks: {...pose.landmarks}..remove(Joint.leftWrist),
            );
      source.emit(timestamp, frame);
      if (ms == 2000) {
        expect(speaker.said.last, 'Move so the camera can see all of you.');
      }
    }
    await tester.pump();
    // The usual repeat interval still applies when the detail changes.
    expect(speaker.said, isNot(contains('Keep your arms in view.')));
    const repeatAt = Duration(seconds: 10);
    source.emit(
      repeatAt,
      PoseFrame(
        timestamp: repeatAt,
        imageWidth: pose.imageWidth,
        imageHeight: pose.imageHeight,
        landmarks: {...pose.landmarks}..remove(Joint.leftWrist),
      ),
    );
    expect(speaker.said.last, 'Keep your arms in view.');
    expect(speaker.said, isNot(contains('Start')));
  });

  group('upside-down phone (PP-2, M1)', () {
    testWidgets('the recorded take upside down never starts coaching; '
        'turned upright it does', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await play(tester, liveTake.map(flipY));
      expect(find.text('Getting ready'), findsOneWidget);
      expect(speaker.said, isNot(contains('Start')));
      // M11: shown and spoken, not "Hold still, starting…".
      const prompt = 'Turn the phone so the camera is at the top.';
      expect(find.text(prompt), findsOneWidget);
      // M11 PR 2: in the cue banner.
      expect(inBanner('framing-prompt', prompt), findsOneWidget);
      expect(find.textContaining('Hold still'), findsNothing);
      expect(speaker.said, contains(prompt));
      expect(tester.widget<Text>(find.byKey(const Key('count'))).data, '0');

      // The same take upright, later on the clock: coaching starts.
      final shift = liveTake.last.timestamp + const Duration(seconds: 1);
      await play(tester, [
        for (final f in liveTake) at(f, f.timestamp + shift),
      ]);
      expect(speaker.said, contains('Start'));
      expect(find.text('Getting ready'), findsNothing);
    });

    testWidgets('turning the phone upside down mid-set pauses at once and '
        'keeps the count', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      final half = liveTake.length ~/ 2;
      await play(tester, liveTake.take(half));
      final before = tester.widget<Text>(find.byKey(const Key('count'))).data;
      expect(int.parse(before!), greaterThan(0));

      // 1.5 s upside down: the pause comes as soon as most of the last 1 s
      // is upside down, not after pauseAfter (2 s) of bad framing.
      final flippedAt = liveTake[half].timestamp;
      await play(
        tester,
        liveTake
            .skip(half)
            .takeWhile(
              (f) =>
                  f.timestamp - flippedAt < const Duration(milliseconds: 1500),
            )
            .map(flipY),
      );
      expect(find.text('Paused'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('count'))).data, before);
      // M11: the prompt shows and is spoken while paused.
      const prompt = 'Paused. Turn the phone so the camera is at the top.';
      expect(find.text(prompt), findsOneWidget);
      expect(inBanner('framing-prompt', prompt), findsOneWidget);
      expect(speaker.said, contains(prompt));
    });
  });

  group('privacy mode (D42, D43(h), M11)', () {
    Finder cover() => find.byKey(const Key('privacy-cover'));

    Future<void> goLive(WidgetTester tester, {bool privacyMode = false}) async {
      await pumpScreen(tester, privacyMode: privacyMode);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }

    testWidgets('off by default; the toggle shows and hides the cover and '
        'stores the choice', (tester) async {
      await goLive(tester);
      expect(cover(), findsNothing);
      await tester.tap(find.text('Skeleton only'));
      await tester.pump();
      expect(cover(), findsOneWidget);
      expect(await settings.loadPrivacyMode(), isTrue);
      await tester.tap(find.text('Skeleton only'));
      await tester.pump();
      expect(cover(), findsNothing);
      expect(await settings.loadPrivacyMode(), isFalse);
    });

    testWidgets('the cover lies under the skeleton and the target guide', (
      tester,
    ) async {
      await goLive(tester, privacyMode: true);
      final layers = tester
          .widget<Stack>(find.byKey(const Key('live-overlay')))
          .children;
      expect(layers.first.key, const Key('privacy-cover'));
      expect((layers[1] as CustomPaint).painter, isA<SkeletonPainter>());
      // The target layer (D61) draws the TargetGuidePainter.
      expect(layers[2], isA<TargetGuideLayer>());
      expect(layers, hasLength(3));
      expect(
        tester
            .widget<CustomPaint>(find.byKey(const Key('target-guide')))
            .painter,
        isA<TargetGuidePainter>(),
      );
    });

    testWidgets('a stored choice covers the picture; the camera and '
        'coaching run the same', (tester) async {
      await goLive(tester, privacyMode: true);
      expect(cover(), findsOneWidget);
      expect(source.running, isTrue);
      await play(tester, liveTake);
      expect(
        tester.widget<Text>(find.byKey(const Key('count'))).data,
        '${wallSlide.labels.script.expectedRepCount}',
      );
    });

    testWidgets(
      'a screen reader reads the toggle as a labelled on/off control',
      (tester) async {
        final handle = tester.ensureSemantics();
        await goLive(tester);
        expect(
          tester.getSemantics(find.text('Skeleton only')),
          matchesSemantics(
            label: 'Skeleton only',
            hint: 'Hides the camera picture on screen',
            hasToggledState: true,
            isToggled: false,
            isButton: false,
            hasTapAction: true,
            isFocusable: true,
            hasFocusAction: true,
          ),
        );
        handle.dispose();
      },
    );
  });

  group('target overlay (D42, M4, M11)', () {
    TargetGuidePainter painter(WidgetTester tester) =>
        tester
                .widget<CustomPaint>(find.byKey(const Key('target-guide')))
                .painter!
            as TargetGuidePainter;

    testWidgets('the painter gets no guide while getting ready, and the '
        'wall slide line once coaching', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      final half = liveTake.length ~/ 2;
      await play(tester, liveTake.take(20));
      expect(find.text('Getting ready'), findsOneWidget);
      expect(painter(tester).guide.value, isNull);
      await play(tester, liveTake.skip(20).take(half));
      expect(painter(tester).mirrorDisplay, isTrue, reason: 'front camera');
      final guide = painter(tester).guide.value;
      expect(guide, isA<TargetLine>());
      expect(guide!.target, 1.35);
    });

    testWidgets(
      'the line is reached during reps and not at the start position',
      (tester) async {
        await pumpScreen(tester);
        await tester.tap(find.text("I'm set up"));
        await tester.pump();
        final reached = <bool>[];
        for (final f in liveTake) {
          source.emit(f.timestamp, f);
          if (painter(tester).guide.value case final g?) reached.add(g.reached);
        }
        await tester.pump();
        // The take has full reps that reach the target.
        expect(reached, contains(true));
        expect(reached, contains(false));
      },
    );
  });

  group('target mode: one burst per hit (D61)', () {
    TargetGuidePainter painter(WidgetTester tester) =>
        tester
                .widget<CustomPaint>(find.byKey(const Key('target-guide')))
                .painter!
            as TargetGuidePainter;

    int shownCount(WidgetTester tester) =>
        int.parse(tester.widget<Text>(find.byKey(const Key('count'))).data!);

    /// Plays [frames] one at a time, 40 ms apart on the animation clock as
    /// on the camera, and returns the shown rep count at the start of each
    /// burst (so the burst of rep n is at count n - 1). A burst that starts
    /// over while running counts as a new one.
    Future<List<int>> burstsDuring(
      WidgetTester tester,
      Iterable<PoseFrame> frames,
    ) async {
      final starts = <int>[];
      var running = false;
      var last = 0.0;
      for (final f in frames) {
        source.emit(f.timestamp, f);
        await tester.pump(const Duration(milliseconds: 40));
        final v = painter(tester).burst?.value ?? 0;
        final now = v > 0 && v < 1;
        // A new burst: one starts, or a running one starts over.
        if (now && (!running || v < last)) starts.add(shownCount(tester));
        running = now;
        last = v;
      }
      return starts;
    }

    testWidgets('wall slide: every counted rep bursts once', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      final starts = await burstsDuring(tester, liveTake);
      final expected = wallSlide.labels.script.expectedRepCount;
      expect(shownCount(tester), expected);
      expect(starts, [for (var n = 0; n < expected; n++) n]);
      // One hit per rep, each a single burst.
      final layer = tester.widget<TargetGuideLayer>(
        find.byType(TargetGuideLayer),
      );
      expect(layer.hits.value, expected);
    });

    testWidgets('split squat: the shallow reps that still count do not '
        'burst', (tester) async {
      // Take 1 of 28 Nov: reps 9 to 11 count but stay shallower than the
      // 110 degree target (the partial-depth cue flags them).
      final take = PoseFixture.decode(
        File(
          'packages/coach_core/test/fixtures/recorded/'
          'split_squat_side_v2_front_developer_20261128T093940Z.json',
        ).readAsStringSync(),
      );
      final live = [
        for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40)
          at(take.frames.first, Duration(milliseconds: ms)),
        for (final f in take.frames) at(f, f.timestamp + leadIn),
      ];
      await pumpScreen(tester, exerciseId: 'split_squat', nearSide: Side.left);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      final starts = await burstsDuring(tester, live);
      expect(shownCount(tester), 11);
      expect(starts, [for (var n = 0; n < 8; n++) n]);
    });

    testWidgets('Reduce Motion: no burst; hits still show as reached', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpScreen(tester);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      var reachedFrames = 0;
      for (final f in liveTake) {
        source.emit(f.timestamp, f);
        await tester.pump(const Duration(milliseconds: 40));
        expect(painter(tester).burst, isNull);
        if (painter(tester).guide.value?.reached ?? false) reachedFrames++;
      }
      final layer = tester.widget<TargetGuideLayer>(
        find.byType(TargetGuideLayer),
      );
      expect(layer.hits.value, wallSlide.labels.script.expectedRepCount);
      expect(reachedFrames, greaterThan(0));
    });
  });

  testWidgets('elbow reminders replace milestones on four and six', (
    tester,
  ) async {
    await pumpScreen(tester, targetReps: 8);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    // Start between reps 4 and 5 of take 1, then loop to the first clean
    // rep. The recorded flags on 7–9 now land on 3–5 of this set.
    const start = Duration(milliseconds: 7600);
    final frames = wallSlide.frames;
    final offset =
        frames.last.timestamp - start + const Duration(milliseconds: 40);
    await play(tester, [
      ...liveTake.takeWhile((f) => f.timestamp < leadIn),
      for (final f in frames)
        if (f.timestamp >= start) at(f, leadIn + f.timestamp - start),
      for (final f in frames) at(f, leadIn + offset + f.timestamp),
    ]);
    await tester.pumpAndSettle();
    expect(speaker.said.skipWhile((s) => s != '1'), [
      '1',
      '2',
      'Keep your elbows level.',
      'Elbows level.',
      'Elbows level.',
      "That's it.",
      '7',
      '8. Done.',
    ]);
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
    // Since 28 Nov 2026 the shipped uneven-elbow rule has a threshold; on
    // take 1 it flags reps 7 to 9. Per D34 that is a correction on rep 7,
    // the shorter repeat on reps 8 and 9, and "That's it." on rep 10; these
    // are the only things spoken besides prompts and counts.
    expect(
      speaker.said
          .where(
            (s) => !{
              'Get into position. I will start when I can see you.',
              'Start',
              for (var i = 1; i <= expected; i++) '$i',
            }.contains(s),
          )
          .toList(),
      [
        'Keep your elbows level.',
        'Elbows level.',
        'Elbows level.',
        "That's it.",
      ],
    );

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(source.running, isFalse);
    expect(find.text('$expected reps'), findsOneWidget);
    // Reps 7, 8 and 9 of take 1 are flagged (recorded_wall_slide_28nov_test).
    // The rep row's total line (D44, M9) replaced "3 of N reps had a form
    // cue:".
    expect(
      find.text('${expected - 3} of $expected reps without a form cue'),
      findsOneWidget,
    );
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

  testWidgets('a fired rule shows and speaks its cue at the end of every '
      'faulty rep, and flags it (FC-4, FC-7, D34, D38)', (tester) async {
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
    // M11 PR 2: in the cue banner, as a form cue.
    expect(inBanner('form-cue', cue), findsOneWidget);
    expect(
      tester.widget<CueBanner>(find.byKey(const Key('form-cue'))).kind,
      CueBannerKind.formCue,
    );

    await play(tester, liveTake.skip(firstRepEnd));
    final expected = wallSlide.labels.script.expectedRepCount;
    // D38: every faulty rep is corrected, so each rep speaks one cue in
    // place of its count (this rule has no shorter repeat text, so the same
    // words). On reps 7 to 9 the shipped uneven-elbow rule also fires and,
    // having the higher priority, is the one spoken.
    expect(
      speaker.said
          .where(
            (s) => !{
              'Get into position. I will start when I can see you.',
              'Start',
              for (var i = 1; i <= expected; i++) '$i',
            }.contains(s),
          )
          .toList(),
      [
        for (var i = 1; i <= 6; i++) cue,
        'Keep your elbows level.',
        'Elbows level.',
        'Elbows level.',
        for (var i = 10; i <= expected; i++) cue,
      ],
    );
    expect(speaker.saidWithoutInterrupting, isNot(contains(cue)));
    for (var i = 1; i <= expected; i++) {
      expect(speaker.said, isNot(contains('$i')));
    }
    // The last rep's cue is still showing when the take ends; a few seconds
    // later it has left the screen.
    expect(find.text(cue), findsOneWidget);
    final last = liveTake.last;
    await play(tester, [
      for (var ms = 40; ms <= 6000; ms += 40)
        at(last, last.timestamp + Duration(milliseconds: ms)),
    ]);
    expect(find.text(cue), findsNothing);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(
      // The rep row's total line (D44, M9).
      find.text('0 of $expected reps without a form cue'),
      findsOneWidget,
    );
    expect(find.text(cue), findsOneWidget);
    expect(find.text('$expected reps'), findsNWidgets(2));
  });

  testWidgets('a cue on the last rep is spoken with "N. Done." so it is not '
      'cut off (D34)', (tester) async {
    await pumpScreen(
      tester,
      targetReps: 3,
      wallSlideThresholds: {'partial_range': 100},
    );
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await play(tester, liveTake);
    await tester.pumpAndSettle();
    const cue = 'Slide your arms a little higher, if it feels comfortable.';
    expect(speaker.said.last, '$cue 3. Done.');
    expect(speaker.said.where((s) => s == cue).length, 2);
  });

  testWidgets('the final elbow reminder is joined to the count '
      '(D34)', (tester) async {
    // Any difference counts as uneven (test-only threshold), so every rep
    // is corrected and rep 3 gets the repeat form.
    await pumpScreen(
      tester,
      targetReps: 3,
      wallSlideThresholds: {'uneven_elbow_height': 0},
    );
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    await play(tester, liveTake);
    await tester.pumpAndSettle();
    expect(speaker.said, contains('Keep your elbows level.'));
    expect(speaker.said.last, 'Elbows level. 3. Done.');
  });

  test('withoutAttentionWord', () {
    expect(
      withoutAttentionWord('Wait, one elbow is lower. Keep them level.'),
      'One elbow is lower. Keep them level.',
    );
    expect(
      withoutAttentionWord('Wait. Keep your elbows level.'),
      'Keep your elbows level.',
    );
    expect(withoutAttentionWord("That's it."), "That's it.");
    expect(withoutAttentionWord('Waiting is fine.'), 'Waiting is fine.');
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
    // The last rep is counted once, in "3. Done.", not also as "3".
    expect(speaker.said, containsAllInOrder(['1', '2', '3. Done.']));
    expect(speaker.said, isNot(contains('3')));
  });

  group('per-side exercise: the other side (D29)', () {
    const prompt =
        'Switch legs. Do the same number of reps at your own pace. This '
        "side isn't tracked. Tap Done when you finish.";
    final splitSquat = PoseFixture.decode(
      File(
        'packages/coach_core/test/fixtures/recorded/'
        'split_squat_side_v2_front_developer_20261117T073602Z.json',
      ).readAsStringSync(),
    );
    final splitSquatLive = [
      for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40)
        at(splitSquat.frames.first, Duration(milliseconds: ms)),
      for (final f in splitSquat.frames) at(f, f.timestamp + leadIn),
    ];

    /// What the screen reported, in order (D29).
    late List<String> reported;

    Future<List<(ExerciseSummary, SelfReportedSide?)>> coachLeftSide(
      WidgetTester tester, {
      int? targetReps,
    }) async {
      final finished = <(ExerciseSummary, SelfReportedSide?)>[];
      reported = [];
      await pumpScreen(
        tester,
        exerciseId: 'split_squat',
        perSide: true,
        targetReps: targetReps,
        onCoachedSideDone: (summary, side) =>
            reported.add('coached ${side.name}: ${summary.repCount} reps'),
        onOtherSide: (other) => reported.add('other $other'),
        onFinished: (summary, other) {
          reported.add('finished');
          finished.add((summary, other));
        },
      );
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await play(tester, splitSquatLive);
      await tester.pumpAndSettle();
      if (targetReps == null) {
        await tester.tap(find.text('Stop'));
        await tester.pumpAndSettle();
      }
      return finished;
    }

    testWidgets('the coached left side ends in the other-side step, shown '
        'and spoken, with the camera off', (tester) async {
      await coachLeftSide(tester, targetReps: 2);
      expect(
        tester.widget<Text>(find.byKey(const Key('other-side-prompt'))).data,
        prompt,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('coached-side-result'))).data,
        'Left side done: 2 reps',
      );
      // Said after the count, in one utterance, so neither cuts the other.
      expect(speaker.said.last, '2. Done. $prompt');
      expect(source.running, isFalse);
    });

    testWidgets('the coached side is reported as soon as it ends, before '
        'the prompt is answered; the other side when it is', (tester) async {
      await coachLeftSide(tester, targetReps: 2);
      expect(find.byKey(const Key('other-side-prompt')), findsOneWidget);
      expect(reported, ['coached left: 2 reps']);
      await tester.tap(find.byKey(const Key('other-side-done')));
      await tester.pumpAndSettle();
      expect(reported, [
        'coached left: 2 reps',
        'other SelfReportedSide(right, done: true)',
      ]);
      await tapDone(tester);
      expect(reported.last, 'finished');
      expect(reported, hasLength(3));
    });

    for (final skip in [true, false]) {
      testWidgets('${skip ? 'Skip' : 'Back'} reports the other side as '
          'skipped', (tester) async {
        await coachLeftSide(tester);
        if (skip) {
          await tester.tap(find.byKey(const Key('other-side-skip')));
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(reported, [
          startsWith('coached left'),
          'other SelfReportedSide(right, done: false)',
        ]);
      });
    }

    testWidgets('no timer: the step waits for Done', (tester) async {
      await coachLeftSide(tester);
      await tester.pump(const Duration(minutes: 10));
      expect(find.byKey(const Key('other-side-prompt')), findsOneWidget);
      expect(find.byKey(const Key('summary-count')), findsNothing);
    });

    testWidgets('Done credits the right side as self-reported; the measured '
        'summary is the left side\'s alone', (tester) async {
      final finished = await coachLeftSide(tester);
      final left = tester
          .widget<Text>(find.byKey(const Key('coached-side-result')))
          .data;
      await tester.tap(find.byKey(const Key('other-side-done')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('summary-other-side'))).data,
        'Right side: done at your own pace, not tracked',
      );
      await tapDone(tester);
      final (summary, other) = finished.single;
      expect(other, const SelfReportedSide(side: Side.right, done: true));
      expect(left, 'Left side done: ${summary.repCount} reps');
    });

    testWidgets('Skip keeps the left side without crediting the right', (
      tester,
    ) async {
      final finished = await coachLeftSide(tester);
      await tester.tap(find.byKey(const Key('other-side-skip')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('summary-other-side'))).data,
        'Right side: skipped',
      );
      await tapDone(tester);
      expect(
        finished.single.$2,
        const SelfReportedSide(side: Side.right, done: false),
      );
    });

    testWidgets('Back on the other-side step counts as Skip', (tester) async {
      await coachLeftSide(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('summary-other-side'))).data,
        'Right side: skipped',
      );
    });

    testWidgets('without a per-side dosage there is no other-side step', (
      tester,
    ) async {
      final finished = <SelfReportedSide?>[];
      reported = [];
      await pumpScreen(
        tester,
        exerciseId: 'split_squat',
        onCoachedSideDone: (_, _) => reported.add('coached'),
        onOtherSide: (_) => reported.add('other'),
        onFinished: (_, other) => finished.add(other),
      );
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('other-side-prompt')), findsNothing);
      expect(find.byKey(const Key('summary-other-side')), findsNothing);
      await tapDone(tester);
      expect(finished, [null]);
      expect(reported, isEmpty);
    });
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
