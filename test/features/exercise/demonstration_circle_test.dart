/// The demonstration in the exercise screen's tinted circle (M12, D54,
/// U2): it loops, mirrored; Pause in the top bar holds the frame; reduced
/// motion gives a still until Play; a missing clip never blocks Start.
/// Replaces the dark-frame player's tests with the same behaviours.
library;

import 'dart:io';
import 'dart:ui' show AccessibilityFeatures;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/content_assets.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/widgets/pose_figure.dart';
import 'package:posture_coach/features/exercise/demonstration.dart';
import 'package:posture_coach/features/exercise/demonstration_circle.dart';
import 'package:posture_coach/features/exercise/exercise_screen.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';

import '../../support/accessibility.dart';
import '../../support/test_content.dart';

/// The shipped clip of [id], cropped as the app crops it.
DemonstrationClip _shipped(String id) => DemonstrationClip.decode(
  File(demonstrationPath(id)).readAsStringSync(),
).croppedToFigure(marginShare: demonstrationMarginShare);

final _figure = find.byKey(const ValueKey('demonstration_figure'));
final _playPause = find.byKey(const ValueKey('demonstration_play_pause'));

PoseFigurePainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_figure).painter! as PoseFigurePainter;

/// The time in [clip] of the frame on screen.
Duration _shownTime(WidgetTester tester, DemonstrationClip clip) {
  final points = _painter(tester).points;
  final i = clip.frames.indexWhere((f) => mapEquals(f.points, points));
  expect(i, isNot(-1), reason: 'the figure is not one of the clip frames');
  return clip.frames[i].time;
}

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
  late HomeContent shipped;
  setUpAll(() async => shipped = await loadHomeContent(testAssetReader()));

  for (final (id, name) in [
    ('wall_slide', 'Wall slide'),
    ('split_squat', 'Split squat'),
  ]) {
    testWidgets('$name: the circle loads the clip, mirrored, in one box, '
        'and loops', (tester) async {
      final clip = _shipped(id);
      await _open(tester, id);

      expect(find.byKey(const ValueKey('demonstration')), findsOneWidget);
      final painter = _painter(tester);
      expect(painter.mirror, isTrue);
      // One box for the whole clip, so the figure does not jump.
      expect(
        painter.rawBounds,
        PoseFigurePainter.unionBounds([
          for (final f in clip.frames)
            if (PoseFigure.canDraw(f)) f.points,
        ], mirror: true),
      );
      final first = _shownTime(tester, clip);

      // It moves on, reaches the end, and starts again.
      final times = <Duration>[first];
      const step = Duration(milliseconds: 20);
      for (var t = Duration.zero; t < clip.loopLength * 2; t += step) {
        await tester.pump(step);
        final now = _shownTime(tester, clip);
        if (now != times.last) times.add(now);
      }
      final start = id == 'split_squat' ? 10 : 0;
      final end = id == 'split_squat' ? 42 : clip.frames.length - 1;
      final expected = clip.frames.getRange(start, end + 1).map((f) => f.time);
      expect(times, containsAll(expected));
      expect(times, everyElement(isIn(expected)));
      final wraps = [
        for (var i = 1; i < times.length; i++)
          if (times[i] < times[i - 1]) i,
      ];
      expect(wraps, isNotEmpty, reason: 'never looped: $times');
      expect(times[wraps.first], clip.frames[start].time);
    });
  }

  test('loop preserves source timing and only trims the reviewed take', () {
    final source = _shipped('split_squat');
    final loop = demonstrationLoop(source);
    expect(loop.frames, hasLength(33));
    for (var i = 0; i < 33; i++) {
      expect(
        loop.frames[i].time,
        source.frames[i + 10].time - source.frames[10].time,
      );
      expect(loop.frames[i].points, source.frames[i + 10].points);
    }
    expect(
      loop.frameIndexAt(loop.loopLength - const Duration(microseconds: 1)),
      32,
    );
    expect(loop.frameIndexAt(loop.loopLength), 0);
    final replacement = DemonstrationClip.decode(
      File(demonstrationPath('split_squat')).readAsStringSync().replaceFirst(
        source.sourceFixture,
        'replacement.json',
      ),
    );
    expect(demonstrationLoop(replacement), same(replacement));
    final wall = _shipped('wall_slide');
    expect(demonstrationLoop(wall), same(wall));
  });

  testWidgets('Pause holds the frame; Play carries on from it', (tester) async {
    final clip = _shipped('wall_slide');
    await _open(tester, 'wall_slide');
    expect(find.byTooltip('Pause demonstration'), findsOneWidget);

    await tester.tap(_playPause);
    await tester.pump();
    final held = _shownTime(tester, clip);
    expect(find.byTooltip('Play demonstration'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(_shownTime(tester, clip), held);
    // Paused, nothing is animating: the app settles.
    await tester.pumpAndSettle();

    await tester.tap(_playPause);
    await tester.pump();
    expect(_shownTime(tester, clip), held);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_shownTime(tester, clip), isNot(held));
    expect(find.byTooltip('Pause demonstration'), findsOneWidget);
  });

  group('reduced motion', () {
    for (final id in ['wall_slide', 'split_squat']) {
      testWidgets('$id: a still frame halfway through, until Play', (
        tester,
      ) async {
        final clip = _shipped(id);
        final middle =
            clip.frames[id == 'split_squat' ? 25 : clip.middleFrameIndex].time;
        await _open(tester, id, reduceMotion: true);

        expect(_shownTime(tester, clip), middle);
        expect(find.byTooltip('Play demonstration'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        expect(_shownTime(tester, clip), middle);
        // Nothing animates, so the app settles.
        await tester.pumpAndSettle();
        expect(_shownTime(tester, clip), middle);

        // The user may still choose to play it.
        await tester.tap(_playPause);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(_shownTime(tester, clip) > middle, isTrue);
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
    expect(_shownTime(tester, clip), middle);
    expect(find.byTooltip('Play demonstration'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(_shownTime(tester, clip), middle);

    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_shownTime(tester, clip) > middle, isTrue);
    expect(find.byTooltip('Pause demonstration'), findsOneWidget);
  });

  testWidgets('a new clip starts from its own first frame', (tester) async {
    final base = _shipped('wall_slide');
    final exercise = shipped.exercises.exercises['wall_slide']!;
    // Four frames of the shipped figure, each moved right, so each frame
    // and each clip is told apart by its points.
    DemonstrationClip clip(double dx) => DemonstrationClip(
      exercise: 'wall_slide',
      cameraView: CameraView.front,
      imageWidth: base.imageWidth,
      imageHeight: base.imageHeight,
      sourceFixture: 'take.json',
      sourceRep: 1,
      minLikelihood: 0.5,
      frames: [
        for (final ms in [0, 100, 200, 300])
          DemonstrationFrame(
            time: Duration(milliseconds: ms),
            points: {
              for (final MapEntry(key: j, value: p)
                  in base.frames.first.points.entries)
                j: ImagePoint(p.x + dx + ms / 10, p.y),
            },
          ),
      ],
    );
    Widget circle(DemonstrationClip c, bool? choice) => MaterialApp(
      home: Scaffold(
        body: DemonstrationCircle(
          clip: c,
          exercise: exercise,
          size: 112,
          choice: choice,
        ),
      ),
    );
    final a = clip(10);
    final b = clip(60);
    await tester.pumpWidget(circle(a, null));
    await tester.pump(const Duration(milliseconds: 250));
    expect(_shownTime(tester, a), const Duration(milliseconds: 200));
    // Paused part way, so the position to carry over is not the start.
    await tester.pumpWidget(circle(a, false));
    await tester.pump();

    await tester.pumpWidget(circle(b, false));
    expect(_shownTime(tester, b), Duration.zero);
    await tester.pumpWidget(circle(b, true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(_shownTime(tester, b), const Duration(milliseconds: 100));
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
      testWidgets('$what: no circle and no pause button, and Start still '
          'opens coaching', (tester) async {
        // Camera privacy not yet acknowledged: coaching opens on its note
        // (ON-3), with no camera or speech to fake.
        final container = await _open(
          tester,
          'wall_slide',
          assets: assets,
          onboarding: const OnboardingRecord(disclaimerAccepted: true),
        );
        expect(find.byKey(const ValueKey('demonstration')), findsNothing);
        expect(_playPause, findsNothing);
        // The rest of the screen is there.
        expect(find.byKey(const ValueKey('stop_note')), findsOneWidget);
        expect(find.byKey(const ValueKey('open_setup')), findsOneWidget);

        await tapKey(tester, 'start_exercise');
        expect(locationOf(container), Routes.coach('wall_slide'));
      });
    }
  });

  group('accessibility (NF-8)', () {
    testWidgets('the pause control is labelled and big enough; the figure '
        'is read with the name, before the details', (tester) async {
      await _open(tester, 'wall_slide', reduceMotion: true);
      await tester.pumpAndSettle();
      await expectMeetsGuidelines(tester);

      final handle = tester.ensureSemantics();
      const label = 'Silhouette of one recorded rep of Wall slide, paused';
      expect(find.bySemanticsLabel(label), findsOneWidget);
      final order = readingOrder(tester);
      expect(order.indexOf(label), greaterThan(order.indexOf('Back')));
      // "Phone" is read with its value, as one item.
      final phone = order.indexWhere((l) => l.startsWith('Phone'));
      expect(phone, isNot(-1));
      expect(order.indexOf(label), lessThan(phone));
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
