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

  /// Coaches 10 split squat reps of the take with the depth cue at [depth],
  /// a test-only threshold: a rep is flagged when its smallest knee angle is
  /// above it. Returns what was said.
  Future<FakeSpeaker> coachTenReps(
    WidgetTester tester, {
    required double depth,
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
              adultConfirmed: true,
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
        child: const MaterialApp(
          home: CoachingScreen(exerciseId: 'split_squat', targetReps: 10),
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
    for (final f in liveTake) {
      source.emit(f.timestamp, f);
    }
    await tester.pumpAndSettle();

    return speaker;
  }

  List<String> afterStart(FakeSpeaker speaker) =>
      speaker.said.sublist(speaker.said.indexOf('Start') + 1);

  testWidgets('10 flagged split squat reps: a correction on every rep, the '
      'last without "Wait" (FC-4, D34, D38)', (tester) async {
    // No knee angle is 0 or less, so every rep is flagged.
    final speaker = await coachTenReps(tester, depth: 0);
    const short = "Wait. Back knee lower, if it's comfortable.";
    expect(afterStart(speaker), [
      "Wait, that one was shallow. Lower your back knee, if it's "
          'comfortable.',
      for (var rep = 2; rep <= 9; rep++) short,
      "Back knee lower, if it's comfortable. 10. Done.",
    ]);
  });

  testWidgets('reps with no cue are counted without cutting off speech '
      '(NF-9, D34)', (tester) async {
    // No knee angle is above 180, so no rep is flagged.
    final speaker = await coachTenReps(tester, depth: 180);
    final counts = [for (var rep = 1; rep <= 9; rep++) '$rep'];
    expect(afterStart(speaker), [...counts, '10. Done.']);
    expect(speaker.saidWithoutInterrupting, counts);
  });
}
