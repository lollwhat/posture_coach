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
import 'package:posture_coach/features/intake/intake_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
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

  /// Onboarded app with a shoulders-only programme: wall slide, 2 × 8.
  Future<ProviderContainer> openProgramme(
    WidgetTester tester, {
    OnboardingRecord onboarding = completedOnboarding,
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
    await tapKey(tester, 'region_shoulders');
    await tapText(tester, 'Continue');
    await answerRedFlagsNo(tester);
    await tapKey(tester, 'time_long');
    await tapKey(tester, 'shoulders_more_no');
    await tapText(tester, 'View my programme');
    expect(find.byType(ProgrammeScreen), findsOneWidget);
    expect(find.text('2 × 8 reps'), findsOneWidget);
    return container;
  }

  /// Taps Start and waits for the exercise data to load (real async).
  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(OutlinedButton, 'Start'));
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
    // Ended by itself at the prescribed 8 reps. Rep 8 of take 1 is flagged
    // (uneven elbows), so per D34 its cue is spoken with "8. Done." and
    // without "Wait"; rep 7 got the full correction.
    expect(find.text('8 reps'), findsOneWidget);
    expect(speaker.said.last, 'Keep your elbows level. 8. Done.');

    await tapText(tester, 'Done');
    expect(locationOf(container), Routes.programme);
    expect(find.byType(CoachingScreen), findsNothing);
    // One Start coaches one set of the two prescribed.
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('done_wall_slide'))).data,
      // Take 1 (28 Nov 2026): reps 7 and 8 have uneven elbows, and the
      // shipped uneven-elbow cue flags them (recorded_wall_slide_28nov_test).
      'Set 1 of 2 done: 8 reps, 2 with a form cue',
    );
    expect(find.text('Start set 2'), findsOneWidget);
    expect(
      container.read(programmeRunProvider)['wall_slide']!.single.reps.length,
      8,
    );
    // Leaving the screen disposed the camera source.
    expect(source.disposed, isTrue);
  });

  testWidgets('the first Start shows the camera-privacy explanation before '
      'the setup step and the camera request; later Starts do not (ON-3, '
      'ON-4, D28)', (tester) async {
    await openProgramme(
      tester,
      onboarding: const OnboardingRecord(
        disclaimerAccepted: true,
        adultConfirmed: true,
      ),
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
    await start(tester);
    expect(find.text('Your camera stays private'), findsNothing);
    expect(find.text('Set up'), findsOneWidget);
  });

  testWidgets('the whole workout can be done with the main action alone, '
      'ending with Finish session and a summary (D28)', (tester) async {
    final container = await openProgramme(tester);
    final main = find.byKey(const ValueKey('main_action'));

    for (final label in [
      'Start Test wall slide',
      'Start set 2 of 2: Test wall slide',
    ]) {
      expect(
        find.descendant(of: main, matching: find.text(label)),
        findsOneWidget,
      );
      await tester.tap(main);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      for (final f in liveTake) {
        source.emit(f.timestamp, f);
      }
      await tester.pumpAndSettle();
      await tapText(tester, 'Done');
      expect(locationOf(container), Routes.programme);
    }

    expect(
      find.descendant(of: main, matching: find.text('Finish session')),
      findsOneWidget,
    );
    await tester.tap(main);
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.sessionFinished);
    expect(
      find.text('Well done, you did every exercise in your programme.'),
      findsOneWidget,
    );
    await tapText(tester, 'Done');
    expect(locationOf(container), Routes.programme);
    final stored =
        (await container.read(userDataStoreProvider).sessions()).single;
    expect(stored.completed, isTrue);
    expect(stored.finishedAt, isNotNull);
    expect(stored.sets, hasLength(2));
  });

  testWidgets('split squat through the programme: left side coached, right '
      'side self-reported, stored apart, Skip does not count and moves '
      'on (D29)', (tester) async {
    source = FakePoseSource();
    speaker = FakeSpeaker();
    rootBundle.clear();
    final container = await pumpApp(
      tester,
      overrides: [
        poseSourceFactoryProvider.overrideWithValue(
          () => source = FakePoseSource(),
        ),
        speakerFactoryProvider.overrideWithValue(() => speaker),
      ],
    );
    await tapKey(tester, 'region_hips');
    await tapText(tester, 'Continue');
    await answerRedFlagsNo(tester);
    await tapKey(tester, 'time_long');
    await tapKey(tester, 'hips_more_no');
    await tapText(tester, 'View my programme');

    final storedAtPrompt = <int>[];
    Future<void> leftSideThen(String key) async {
      await tester.tap(find.byKey(const ValueKey('main_action')));
      await tester.pump();
      for (var i = 0; i < 50; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text("I'm set up"));
      await tester.pump();
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('other-side-prompt')), findsOneWidget);
      // The left side is already stored, before Done or Skip: closing the
      // app now keeps it.
      final stored =
          (await container.read(userDataStoreProvider).sessions()).single.sets;
      expect(stored.last.coachedSide, Side.left);
      expect(stored.last.selfReported, isNull);
      storedAtPrompt.add(stored.length);
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tapText(tester, 'Done');
      expect(locationOf(container), Routes.programme);
    }

    await leftSideThen('other-side-done');
    String progress() => tester
        .widget<Text>(find.byKey(const ValueKey('done_split_squat')))
        .data!;
    expect(
      progress(),
      'Set 1 of 3 done: Left side 0 reps (tracked); right side done, '
      'not tracked',
    );

    await leftSideThen('other-side-skip');
    expect(
      progress(),
      '1 of 3 sets done. Last set: Left side 0 reps (tracked); right side '
      'skipped',
    );
    // The skipped set is not offered again: the main action moves on.
    expect(find.text('Start set 3 of 3: Test split squat'), findsOneWidget);
    expect(storedAtPrompt, [1, 2]);

    final sets =
        (await container.read(userDataStoreProvider).sessions()).single.sets;
    // Done joins the set stored at the prompt; Skip stores nothing.
    expect(
      [for (final s in sets) (s.coachedSide, s.selfReported)],
      [
        (Side.left, const SelfReportedSide(side: Side.right, done: true)),
        (Side.left, null),
      ],
    );
    expect(sets.every((s) => s.reps.isEmpty), isTrue);

    await leftSideThen('other-side-skip');
    expect(find.text('Finish session'), findsOneWidget);
  });

  testWidgets('a coached set is saved to history through the coaching '
      'route (HE-1)', (tester) async {
    final container = await openProgramme(tester);
    await start(tester);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    for (final f in liveTake) {
      source.emit(f.timestamp, f);
    }
    await tester.pumpAndSettle();
    await tapText(tester, 'Done');

    final sessions = await container.read(userDataStoreProvider).sessions();
    final set = sessions.single.sets.single;
    expect(set.exerciseId, 'wall_slide');
    expect(set.exerciseName, 'Test wall slide');
    expect(set.reps, hasLength(8));
    expect(set.finishedAt.isBefore(set.startedAt), isFalse);
    expect(
      sessions.single.programmeId,
      container.read(intakeControllerProvider).programmeId,
    );
  });

  testWidgets('Android Back on the summary step keeps a wall slide set, as the '
      'split squat keeps its coached side (known issue from #17)', (
    tester,
  ) async {
    final container = await openProgramme(tester);
    await start(tester);
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    for (final f in liveTake) {
      source.emit(f.timestamp, f);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-count')), findsOneWidget);

    // System Back (Android back button) instead of Done. On iOS the edge
    // swipe is off on this step (PopScope canPop: false).
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(locationOf(container), Routes.programme);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('done_wall_slide'))).data,
      'Set 1 of 2 done: 8 reps, 2 with a form cue',
    );
    final sessions = await container.read(userDataStoreProvider).sessions();
    expect(sessions.single.sets.single.reps, hasLength(8));
  });

  testWidgets('a quick double tap on Start opens coaching once', (
    tester,
  ) async {
    final container = await openProgramme(tester);
    final startButton = find.widgetWithText(OutlinedButton, 'Start');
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

  test('progress text reports sets, reps, form cues and hold time', () {
    RepResult rep(int n, {bool flagged = false}) => RepResult(
      number: n,
      completedAt: Duration(seconds: n),
      flaggedRules: flagged ? const ['r'] : const [],
    );
    final set = ExerciseSummary(
      exerciseId: 'x',
      isHold: false,
      reps: [rep(1), rep(2, flagged: true)],
      held: Duration.zero,
    );
    expect(setText(set), '2 reps, 1 with a form cue');
    final t = DateTime(2026, 11, 20, 9);
    final done = CompletedSet.of(
      set,
      exerciseName: 'X',
      startedAt: t,
      finishedAt: t,
    );
    final twoSets = ProgrammeExercise(
      exerciseId: 'x',
      name: 'X',
      block: ExerciseBlock.strengthening,
      sets: 2,
      reps: 2,
      reasons: const ['Because.'],
      estimatedSeconds: 10,
    );
    expect(
      progressText(twoSets, [done]),
      'Set 1 of 2 done: 2 reps, 1 with a form cue',
    );
    expect(
      progressText(twoSets, [done, done]),
      'All 2 sets done. Last set: 2 reps, 1 with a form cue',
    );
    expect(
      setText(
        ExerciseSummary(
          exerciseId: 'x',
          isHold: true,
          reps: const [],
          held: const Duration(seconds: 65),
        ),
      ),
      'held for 1:05',
    );
  });
}
