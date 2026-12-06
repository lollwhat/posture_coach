import 'dart:io';
import 'dart:ui' show AccessibilityFeatures;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:posture_coach/app/content_assets.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/coaching/pose_spike/skeleton_painter.dart';
import 'package:posture_coach/features/exercise/demonstration.dart';
import 'package:posture_coach/features/exercise/demonstration_player.dart';
import 'package:posture_coach/features/exercise/exercise_screen.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';

import '../../support/accessibility.dart';
import '../../support/test_content.dart';

/// The shipped clip of [id], cropped as the app crops it.
DemonstrationClip _shipped(String id) => DemonstrationClip.decode(
  File(demonstrationPath(id)).readAsStringSync(),
).croppedToFigure(marginShare: demonstrationMarginShare);

final _figure = find.byKey(const ValueKey('demonstration_figure'));
final _playPause = find.byKey(const ValueKey('demonstration_play_pause'));

SkeletonPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_figure).painter! as SkeletonPainter;

/// The time in the clip of the frame on screen.
Duration? _shownTime(WidgetTester tester) =>
    _painter(tester).frame.value?.timestamp;

/// Opens [id]'s exercise screen with demonstrations on. It routes directly
/// and pumps by time: a playing demonstration never lets the app settle.
Future<ProviderContainer> _open(
  WidgetTester tester,
  String id, {
  AssetReader? assets,
  OnboardingRecord onboarding = completedOnboarding,
  bool reduceMotion = false,
  Size screen = tallScreen,
  double textScale = 1,
}) async {
  // Assets the app loads through the bundle are cached across tests, with
  // futures from an earlier test's clock (as in app_flow_test).
  rootBundle.clear();
  // Tall enough that the player and Start are on screen without scrolling.
  useScreen(tester, screen, textScale: textScale);
  if (reduceMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const _ReducedMotion();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final container = await pumpApp(
    tester,
    demonstrations: true,
    assets: assets,
    onboarding: onboarding,
  );
  routerOf(container).push(Routes.exercise(id));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(ExerciseScreen), findsOneWidget);
  return container;
}

class _ReducedMotion implements AccessibilityFeatures {
  const _ReducedMotion();

  @override
  bool get disableAnimations => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => false;
}

void main() {
  for (final (id, name) in [
    ('wall_slide', 'Wall slide'),
    ('split_squat', 'Split squat'),
  ]) {
    testWidgets('$name: the player loads the clip, mirrored, and loops', (
      tester,
    ) async {
      final clip = _shipped(id);
      await _open(tester, id);

      expect(find.text('Demonstration'), findsOneWidget);
      expect(find.text('A stick figure from one recorded rep.'), findsOne);
      final painter = _painter(tester);
      expect(painter.mirrorDisplay, isTrue);
      final first = painter.frame.value!;
      expect(first.imageWidth, clip.imageWidth);
      expect(first.imageHeight, clip.imageHeight);
      // Every frame drawn is one of the clip's frames, point for point.
      final shown = clip.frames.firstWhere((f) => f.time == first.timestamp);
      expect(
        first.landmarks.map((j, l) => MapEntry(j, ImagePoint(l.x, l.y))),
        shown.points,
      );

      // It moves on, reaches the end, and starts again.
      final times = <Duration>[first.timestamp];
      final step = const Duration(milliseconds: 20);
      for (var t = Duration.zero; t < clip.loopLength * 2; t += step) {
        await tester.pump(step);
        final now = _shownTime(tester)!;
        if (now != times.last) times.add(now);
      }
      expect(times, contains(clip.frames.last.time));
      final wraps = [
        for (var i = 1; i < times.length; i++)
          if (times[i] < times[i - 1]) i,
      ];
      expect(wraps, isNotEmpty, reason: 'never looped: $times');
      expect(times[wraps.first], Duration.zero);
    });
  }

  testWidgets('Pause holds the frame; Play carries on from it', (tester) async {
    await _open(tester, 'wall_slide');
    expect(find.byTooltip('Pause demonstration'), findsOneWidget);

    await tester.tap(_playPause);
    await tester.pump();
    final held = _shownTime(tester);
    expect(find.byTooltip('Play demonstration'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(_shownTime(tester), held);
    // Paused, nothing is animating: the app settles.
    await tester.pumpAndSettle();

    await tester.tap(_playPause);
    await tester.pump();
    expect(_shownTime(tester), held);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_shownTime(tester), isNot(held));
    expect(find.byTooltip('Pause demonstration'), findsOneWidget);
  });

  group('reduced motion', () {
    for (final id in ['wall_slide', 'split_squat']) {
      testWidgets('$id: a still frame halfway through, until Play', (
        tester,
      ) async {
        final clip = _shipped(id);
        final middle = clip.frames[clip.middleFrameIndex].time;
        await _open(tester, id, reduceMotion: true);

        expect(_shownTime(tester), middle);
        expect(find.byTooltip('Play demonstration'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        expect(_shownTime(tester), middle);
        // Nothing animates, so the app settles.
        await tester.pumpAndSettle();
        expect(_shownTime(tester), middle);

        // The user may still choose to play it.
        await tester.tap(_playPause);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(_shownTime(tester)! > middle, isTrue);
      });
    }
  });

  testWidgets('reduced motion turned on while playing gives the still; '
      'turned off, it plays on from there', (tester) async {
    final clip = _shipped('wall_slide');
    final middle = clip.frames[clip.middleFrameIndex].time;
    await _open(tester, 'wall_slide');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byTooltip('Pause demonstration'), findsOneWidget);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const _ReducedMotion();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    expect(_shownTime(tester), middle);
    expect(find.byTooltip('Play demonstration'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(_shownTime(tester), middle);

    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_shownTime(tester)! > middle, isTrue);
    expect(find.byTooltip('Pause demonstration'), findsOneWidget);
  });

  testWidgets('a new clip starts from its own first frame', (tester) async {
    DemonstrationClip clip(String exercise, double x) => DemonstrationClip(
      exercise: exercise,
      cameraView: CameraView.front,
      imageWidth: 100,
      imageHeight: 100,
      sourceFixture: 'take.json',
      sourceRep: 1,
      minLikelihood: 0.5,
      frames: [
        for (final ms in [0, 100, 200, 300])
          DemonstrationFrame(
            time: Duration(milliseconds: ms),
            points: {Joint.nose: ImagePoint(x + ms / 10, 50)},
          ),
      ],
    );
    Widget player(DemonstrationClip c) => MaterialApp(
      home: Scaffold(
        body: DemonstrationPlayer(
          clip: c,
          exerciseName: 'Test',
          mirrorDisplay: false,
        ),
      ),
    );
    await tester.pumpWidget(player(clip('a', 10)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(_shownTime(tester), const Duration(milliseconds: 200));
    // Paused part way, so the position to carry over is not the start.
    await tester.tap(_playPause);
    await tester.pump();

    await tester.pumpWidget(player(clip('b', 60)));
    final shown = _painter(tester).frame.value!;
    expect(shown.timestamp, Duration.zero);
    expect(shown.landmarks[Joint.nose]!.x, 60);
    await tester.tap(_playPause);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(_shownTime(tester), const Duration(milliseconds: 100));
  });

  group('no demonstration', () {
    final cases = <String, AssetReader>{
      'missing clip': testAssetReader({demonstrationPath('wall_slide'): null}),
      'malformed clip': testAssetReader({
        demonstrationPath('wall_slide'): '{"formatVersion": 1}',
      }),
      "another exercise's clip": testAssetReader({
        demonstrationPath('wall_slide'): File(
          demonstrationPath('split_squat'),
        ).readAsStringSync(),
      }),
    };
    for (final MapEntry(key: what, value: assets) in cases.entries) {
      testWidgets('$what: no player, and Start still opens coaching', (
        tester,
      ) async {
        // Camera privacy not yet acknowledged: coaching opens on its note
        // (ON-3), with no camera or speech to fake.
        final container = await _open(
          tester,
          'wall_slide',
          assets: assets,
          onboarding: const OnboardingRecord(disclaimerAccepted: true),
        );
        expect(find.byKey(const ValueKey('demonstration')), findsNothing);
        expect(find.text('Demonstration'), findsNothing);
        // The rest of the screen is there.
        expect(find.text('How to set up'), findsOneWidget);

        await tapKey(tester, 'start_exercise');
        expect(locationOf(container), Routes.coach('wall_slide'));
      });
    }
  });

  group('accessibility (NF-8)', () {
    testWidgets('the play control is labelled and big enough', (tester) async {
      await _open(tester, 'wall_slide', reduceMotion: true);
      await tester.pumpAndSettle();
      await expectMeetsGuidelines(tester);

      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Demonstration')),
        isSemantics(label: 'Demonstration', isHeader: true),
      );
      expect(
        find.bySemanticsLabel('Stick figure of one rep of Wall slide, paused'),
        findsOneWidget,
      );
      final order = readingOrder(tester);
      final demo = order.indexOf('Demonstration');
      expect(demo, greaterThan(order.indexOf('How to set up')));
      expect(order.indexOf('What it works'), greaterThan(demo));
      handle.dispose();
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('readable on a small phone at text scale $scale', (
        tester,
      ) async {
        await _open(
          tester,
          'wall_slide',
          reduceMotion: true,
          screen: smallPhone,
          textScale: scale,
        );
        await tester.pumpAndSettle();
        await expectPageReadable(tester);
        await expectReachable(tester, _playPause);
      });
    }
  });
}
