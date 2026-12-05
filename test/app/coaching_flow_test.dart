import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/exercise/exercise_screen.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';

import '../support/coaching_fakes.dart';
import '../support/test_content.dart';

/// The exercise screen starts live coaching for its exercise at the
/// catalogue dosage, and coaching returns to it (M8). Sets, rest, the set
/// summary and saving are M9: nothing is saved yet (developer's decision,
/// M8).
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
  // Standing still until "Start", then the recorded take (11 reps).
  const leadIn = Duration(milliseconds: 1500);
  final liveTake = [
    for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40)
      at(wallSlide.frames.first, Duration(milliseconds: ms)),
    for (final f in wallSlide.frames) at(f, f.timestamp + leadIn),
  ];

  late FakePoseSource source;
  late FakeSpeaker speaker;

  /// Onboarded app on the exercise screen of [exerciseId], opened from
  /// home.
  Future<ProviderContainer> openExercise(
    WidgetTester tester, {
    OnboardingRecord onboarding = completedOnboarding,
    String exerciseId = 'wall_slide',
    String bodyPart = 'Shoulders and upper back',
  }) async {
    source = FakePoseSource();
    speaker = FakeSpeaker();
    rootBundle.clear();
    final container = await pumpApp(
      tester,
      onboarding: onboarding,
      overrides: [
        // A new camera source per coaching run, as the app makes.
        poseSourceFactoryProvider.overrideWithValue(
          () => source = FakePoseSource(),
        ),
        speakerFactoryProvider.overrideWithValue(() => speaker),
      ],
    );
    await openExerciseFromHome(
      tester,
      bodyPartLabel: bodyPart,
      exerciseId: exerciseId,
    );
    expect(find.byType(ExerciseScreen), findsOneWidget);
    return container;
  }

  /// Taps Start and waits for the exercise data to load (real async).
  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('start_exercise')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  testWidgets('Start coaches the exercise to its catalogue reps, then Done '
      'returns to the exercise screen and saves nothing yet (M8)', (
    tester,
  ) async {
    final container = await openExercise(tester);
    await start(tester);

    expect(find.byType(CoachingScreen), findsOneWidget);
    expect(locationOf(container), Routes.coach('wall_slide'));
    expect(find.text('Set up'), findsOneWidget);
    // Camera access is asked for when the camera is first needed (ON-4).
    expect(source.starts, 0);

    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    expect(source.running, isTrue);
    for (final f in liveTake) {
      source.emit(f.timestamp, f);
    }
    await tester.pumpAndSettle();
    // Ended by itself at the catalogue's 10 reps (the take has 11).
    expect(find.text('10 reps'), findsOneWidget);

    await tapText(tester, 'Done');
    expect(locationOf(container), Routes.exercise('wall_slide'));
    expect(find.byType(ExerciseScreen), findsOneWidget);
    expect(find.byType(CoachingScreen), findsNothing);
    // Saving is M9.
    expect(
      await container.read(exerciseHistoryRepositoryProvider).entries(),
      isEmpty,
    );
    // Leaving the screen disposed the camera source.
    expect(source.disposed, isTrue);
  });

  testWidgets('the first Start shows the camera-privacy explanation before '
      'the setup step and the camera request; later Starts do not (ON-3, '
      'ON-4, D28)', (tester) async {
    await openExercise(
      tester,
      onboarding: const OnboardingRecord(disclaimerAccepted: true),
    );
    await start(tester);
    expect(find.text('Your camera stays private'), findsOneWidget);
    expect(find.text('Set up'), findsNothing);
    expect(source.starts, 0);
    await tapText(tester, 'Continue');
    expect(find.text('Set up'), findsOneWidget);
    expect(source.starts, 0);

    // Leave before the camera starts, then start again.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseScreen), findsOneWidget);
    await start(tester);
    expect(find.text('Your camera stays private'), findsNothing);
    expect(find.text('Set up'), findsOneWidget);
  });

  testWidgets('split squat: the left side is coached, then Done or Skip on '
      'the right side returns to the exercise screen (D29)', (tester) async {
    for (final key in ['other-side-done', 'other-side-skip']) {
      final container = await openExercise(
        tester,
        exerciseId: 'split_squat',
        bodyPart: 'Hips and legs',
      );
      await start(tester);
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('other-side-prompt')), findsOneWidget);
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tapText(tester, 'Done');
      expect(
        locationOf(container),
        Routes.exercise('split_squat'),
        reason: key,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Android Back on the summary step returns to the exercise '
      'screen', (tester) async {
    final container = await openExercise(tester);
    await start(tester);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    for (final f in liveTake) {
      source.emit(f.timestamp, f);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-count')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
  });

  testWidgets('a quick double tap on Start opens coaching once', (
    tester,
  ) async {
    final container = await openExercise(tester);
    final startButton = find.byKey(const ValueKey('start_exercise'));
    await tester.tap(startButton);
    await tester.tap(startButton, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      routerOf(container).routerDelegate.currentConfiguration.matches
          .where((m) => m.matchedLocation == Routes.coach('wall_slide'))
          .length,
      1,
    );
  });

  testWidgets('leaving from the setup step returns to the exercise screen', (
    tester,
  ) async {
    final container = await openExercise(tester);
    await start(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.exercise('wall_slide'));
  });
}
