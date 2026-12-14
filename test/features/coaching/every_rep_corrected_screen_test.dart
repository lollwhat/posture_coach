/// D38 on the coaching screen (FC-4, FC-5): a set of split squats that are
/// all flagged is corrected on every rep, and the last one is spoken with
/// "N. Done.", without "Wait" (D34). A set with nothing flagged is counted
/// aloud without cutting off speech (NF-9, D34).
library;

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
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../../support/accessibility.dart';
import '../../support/coaching_fakes.dart';

void main() {
  final take = PoseFixture.decode(
    File(
      'packages/coach_core/test/fixtures/recorded/'
      'split_squat_side_v2_front_developer_20261117T073602Z.json',
    ).readAsStringSync(),
  );

  PoseFrame at(PoseFrame f, Duration t) => PoseFrame(
    timestamp: t,
    imageWidth: f.imageWidth,
    imageHeight: f.imageHeight,
    landmarks: f.landmarks,
  );

  /// Standing still until "Start" is spoken, then the take.
  const leadIn = Duration(milliseconds: 1500);
  final liveTake = [
    for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40)
      at(take.frames.first, Duration(milliseconds: ms)),
    for (final f in take.frames) at(f, f.timestamp + leadIn),
  ];

  /// Coaches split squat reps from the take with the depth cue at [depth],
  /// a test-only threshold: a rep is flagged when its smallest knee angle is
  /// above it. Returns what was said.
  Future<FakeSpeaker> coachReps(
    WidgetTester tester, {
    required double depth,
    int? target = 10,
    int? interruptAtRep,
    bool perSide = false,
    int? restSeconds,
    bool pausedAtSummary = false,
    List<String> expectedBanners = const [],
  }) async {
    final source = FakePoseSource();
    final speaker = FakeSpeaker();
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
          // The shipped data with the test-only threshold.
          exerciseTableProvider.overrideWith(
            (ref) async => ExerciseTable(
              version: 'test',
              exercises: {
                'split_squat': ExerciseDefinition.fromJson(
                  applyDebugThresholds(
                    jsonDecode(
                          File(
                            'assets/exercises/split_squat.json',
                          ).readAsStringSync(),
                        )
                        as Map<String, Object?>,
                    {'partial_depth': depth},
                  ),
                ),
              },
            ),
          ),
        ],
        child: MaterialApp(
          home: CoachingScreen(
            exerciseId: 'split_squat',
            targetReps: target,
            perSide: perSide,
            rest: restSeconds == null
                ? null
                : SummaryRest(seconds: restSeconds, text: (clock) => clock),
            isPaused: () => pausedAtSummary,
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
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
    var bannersSeen = 0;
    for (final f in liveTake) {
      final before = speaker.said.length;
      source.emit(f.timestamp, f);
      if (bannersSeen < expectedBanners.length &&
          speaker.said.length > before &&
          speaker.said.last == expectedBanners[bannersSeen]) {
        await tester.pump();
        expect(
          find.descendant(
            of: find.byKey(const Key('form-cue')),
            matching: find.text(expectedBanners[bannersSeen]),
          ),
          findsOneWidget,
        );
        expectNoClippedText(tester);
        bannersSeen++;
      }
      if (interruptAtRep != null &&
          speaker.said.last == '$interruptAtRep. Halfway.') {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(source.running, isFalse);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(source.running, isTrue);
        // Replay from a steady starting pose, as when stepping back in.
        final resumeAt = f.timestamp + const Duration(seconds: 5);
        for (final resumed in liveTake) {
          final frame = at(resumed, resumeAt + resumed.timestamp);
          source.emit(frame.timestamp, frame);
        }
        break;
      }
    }
    await tester.pumpAndSettle();

    expect(bannersSeen, expectedBanners.length);
    return speaker;
  }

  List<String> afterStart(FakeSpeaker speaker) =>
      speaker.said.sublist(speaker.said.indexOf('Start') + 1);

  testWidgets('split squat corrections match the banner and precede the '
      'final count (FC-4, D34, D38)', (tester) async {
    useScreen(tester, smallPhone);
    const full = 'If comfortable, lower your back knee.';
    const short = 'If comfortable, go lower.';
    // No knee angle is 0 or less, so every rep is flagged.
    final speaker = await coachReps(
      tester,
      depth: 0,
      expectedBanners: [full, short],
    );
    expect(afterStart(speaker), [
      full,
      for (var rep = 2; rep <= 9; rep++) short,
      '$short 10. Done.',
    ]);
  });

  testWidgets('milestones begin with the rep count without cutting off speech '
      '(NF-9, D34)', (tester) async {
    // No knee angle is above 180, so no rep is flagged.
    final speaker = await coachReps(tester, depth: 180);
    final counts = [
      for (var rep = 1; rep <= 9; rep++)
        switch (rep) {
          5 => '5. Halfway.',
          8 => '8. Two to go.',
          _ => '$rep',
        },
    ];
    expect(afterStart(speaker), [...counts, '10. Done.']);
    expect(speaker.saidWithoutInterrupting, counts);
  });

  for (final (target, additionalSpeech) in [
    (null, <String>[]),
    (1, <String>[]),
    (4, <String>[]),
    (5, <String>[]),
    (6, ['4. Two to go.']),
    (7, ['5. Two to go.']),
    (9, ['5. Halfway.', '7. Two to go.']),
  ]) {
    testWidgets('rep progress for a target of $target', (tester) async {
      final speaker = await coachReps(tester, depth: 180, target: target);
      final counts = afterStart(speaker);
      expect(counts, [
        for (var rep = 1; rep <= (target ?? 10); rep++)
          if (rep == target)
            '$rep. Done.'
          else
            additionalSpeech.firstWhere(
              (text) => text.startsWith('$rep. '),
              orElse: () => '$rep',
            ),
      ]);
    });
  }

  testWidgets('interruption keeps the milestone at its counted rep', (
    tester,
  ) async {
    final speaker = await coachReps(
      tester,
      depth: 180,
      target: 9,
      interruptAtRep: 5,
    );
    expect(afterStart(speaker), [
      '1',
      '2',
      '3',
      '4',
      '5. Halfway.',
      'Carry on',
      '6',
      '7. Two to go.',
      '8',
      '9. Done.',
    ]);
  });

  testWidgets('known rest follows the last-rep correction and count', (
    tester,
  ) async {
    final speaker = await coachReps(
      tester,
      depth: 0,
      target: 1,
      restSeconds: 30,
    );
    expect(
      afterStart(speaker).single,
      'If comfortable, lower your back knee. 1. Done. Rest for 30 seconds.',
    );
  });

  testWidgets('a rest already paused on summary entry is quiet', (
    tester,
  ) async {
    final speaker = await coachReps(
      tester,
      depth: 180,
      target: 1,
      restSeconds: 30,
      pausedAtSummary: true,
    );
    expect(afterStart(speaker), ['1. Done.']);
  });

  for (final action in ['Done', 'Skip']) {
    testWidgets('rest waits until the self-paced side answers $action', (
      tester,
    ) async {
      final speaker = await coachReps(
        tester,
        depth: 180,
        target: 1,
        perSide: true,
        restSeconds: 15,
      );
      expect(afterStart(speaker).single, startsWith('1. Done. Switch legs.'));
      expect(speaker.said.last, isNot(contains('Rest')));
      await tester.tap(find.text(action));
      await tester.pump();
      expect(speaker.said.last, 'Rest for 15 seconds.');
      expect(speaker.saidWithoutInterrupting, ['Rest for 15 seconds.']);
    });
  }
}
