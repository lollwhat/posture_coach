import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/programme/programme_run.dart';
import 'package:posture_coach/features/programme/programme_screen.dart';

import '../support/coaching_fakes.dart';
import '../support/test_content.dart';

/// The programme screen starts live coaching for an exercise and gets the
/// exercise back marked done (FC-7; in memory until HE-1).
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
  // Standing still until "Start", then the recorded take (11 reps).
  const leadIn = Duration(milliseconds: 1500);
  final liveTake = [
    for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40)
      at(wallSlide.frames.first, Duration(milliseconds: ms)),
    for (final f in wallSlide.frames) at(f, f.timestamp + leadIn),
  ];

  late FakePoseSource source;
  late FakeSpeaker speaker;

  /// Onboarded app with a shoulders-only programme: wall slide, 2 × 8.
  Future<ProviderContainer> openProgramme(WidgetTester tester) async {
    source = FakePoseSource();
    speaker = FakeSpeaker();
    rootBundle.clear();
    final container = await pumpApp(
      tester,
      overrides: [
        poseSourceFactoryProvider.overrideWithValue(() => source),
        speakerFactoryProvider.overrideWithValue(() => speaker),
      ],
    );
    await tapKey(tester, 'region_shoulders');
    await tapText(tester, 'Continue');
    await tapKey(tester, 'rf1_no');
    await tapKey(tester, 'rf2_no');
    await tapText(tester, 'Continue');
    await tapKey(tester, 'time_long');
    await tapKey(tester, 'shoulders_more_no');
    await tapText(tester, 'See my programme');
    expect(find.byType(ProgrammeScreen), findsOneWidget);
    expect(find.text('2 × 8 reps'), findsOneWidget);
    return container;
  }

  /// Taps Start and waits for the exercise data to load (real async).
  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Start'));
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

  testWidgets('Start coaches the exercise to its prescribed reps, then the '
      'programme shows it done with its summary', (tester) async {
    final container = await openProgramme(tester);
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
    // Ended by itself at the prescribed 8 reps.
    expect(find.text('8 reps'), findsOneWidget);
    expect(speaker.said.last, '8. Done.');

    await tapText(tester, 'Done');
    expect(locationOf(container), Routes.programme);
    expect(find.byType(CoachingScreen), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('done_wall_slide'))).data,
      'Done: 8 reps, no form cues',
    );
    expect(find.text('Do again'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Start'), findsNothing);
    expect(container.read(programmeRunProvider)['wall_slide']!.repCount, 8);
    // The camera was released.
    expect(source.running, isFalse);
  });

  testWidgets('leaving from the setup step does not mark the exercise done', (
    tester,
  ) async {
    final container = await openProgramme(tester);
    await start(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.programme);
    expect(find.byKey(const ValueKey('done_wall_slide')), findsNothing);
    expect(container.read(programmeRunProvider), isEmpty);
  });

  test('doneText reports reps with form cues, and hold time', () {
    RepResult rep(int n, {bool flagged = false}) => RepResult(
      number: n,
      completedAt: Duration(seconds: n),
      flaggedRules: flagged ? const ['r'] : const [],
    );
    expect(
      doneText(
        ExerciseSummary(
          exerciseId: 'x',
          isHold: false,
          reps: [rep(1), rep(2, flagged: true)],
          held: Duration.zero,
        ),
      ),
      'Done: 2 reps, 1 with a form cue',
    );
    expect(
      doneText(
        ExerciseSummary(
          exerciseId: 'x',
          isHold: true,
          reps: const [],
          held: const Duration(seconds: 65),
        ),
      ),
      'Done: held for 1:05',
    );
  });
}
