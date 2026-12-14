import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/voice/voice_targets.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

import '../../support/coaching_fakes.dart';
import '../../support/coaching_run_driver.dart';
import '../../support/test_content.dart';

// Keep the current utterance busy until interrupted or explicitly stopped.
// The ordinary run fake accepts even a non-interrupting prompt while busy.
class _BusySpeaker extends FakeSpeaker implements StoppableSpeaker {
  String? playing;
  final stopped = <String>[];

  @override
  Future<void> say(String text, {bool interrupt = true}) async {
    if (!interrupt && playing != null) return;
    playing = text;
    await super.say(text, interrupt: interrupt);
  }

  @override
  Future<void> stop() async {
    if (playing case final text?) stopped.add(text);
    playing = null;
  }
}

void main() {
  const enabled = bool.fromEnvironment('HEART_VOICE');
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  const reminder = 'Five seconds left.';
  const praise = 'Workout complete. Nicely done.';
  const neutral = 'Check your summary.';
  const side = 'Next up, split squats. Turn so your left side faces the phone.';
  const front = 'Next up, wall slides. Face the phone.';

  testWidgets('standalone counts once, extended rest crosses five twice', (
    tester,
  ) async {
    final run = CoachingRunDriver(tester);
    await run.openExercise(sets: 2);
    await run.start();
    await run.setUpAndPlay();
    expect(run.speaker.said.last, endsWith('10. Done. Rest for 30 seconds.'));
    await tester.pump(const Duration(seconds: 25));
    final rest = find.byKey(const Key('summary-rest'));
    final targets = VoiceScope.maybeOf(tester.element(rest))!;
    expect(targets.addRest(15), 15);
    await tester.pump(const Duration(seconds: 15));
    expect(
      run.speaker.saidWithoutInterrupting.where((s) => s == reminder),
      hasLength(enabled ? 1 : 0),
    );
    await run.startNow();
    await run.play();
    expect(
      run.speaker.said.last,
      endsWith(enabled ? '10. $praise' : '10. Done.'),
    );
    await run.leaveSummary();
    expect(
      run.speaker.said.where((s) => s.contains(praise)),
      hasLength(enabled ? 1 : 0),
    );
  }, variant: ios);

  testWidgets(
    'pause before five freezes rest, resume and change-over never replay',
    (tester) async {
      final run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide', 'split_squat']);
      await run.startStep();
      await run.setUpAndPlay();
      await tester.pump(const Duration(seconds: 23));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
      expect(run.speaker.said, isNot(contains(reminder)));
      await tapText(tester, 'Resume');
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(find.text('Exercise 2 of 2'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapText(tester, 'Resume');
      expect(
        run.speaker.said.where((s) => s == reminder || s == side).toList(),
        enabled ? [reminder, side] : isEmpty,
      );
    },
    variant: ios,
  );

  for (final done in [false, true]) {
    testWidgets('shortened rest, transition and right side done=$done', (
      tester,
    ) async {
      final run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide', 'split_squat']);
      expect(run.speaker.said, isEmpty);
      await run.startStep();
      await run.setUpAndPlay();
      await run.leaveSummary();
      expect(run.speaker.said, isNot(contains(reminder)));
      expect(
        run.speaker.said.where((s) => s == side),
        hasLength(enabled ? 1 : 0),
      );
      await run.startStep();
      await run.setUpAndPlay(take: splitSquatLiveTake);
      expect(run.speaker.said.last, contains('10. Done. Switch legs.'));
      expect(run.speaker.said.last, contains("This side isn't tracked."));
      expect(run.speaker.said.join(), isNot(contains(praise)));
      await tapKey(tester, done ? 'other-side-done' : 'other-side-skip');
      if (enabled) expect(run.speaker.said.last, done ? praise : neutral);
      await run.leaveSummary();
      expect(
        run.speaker.said.where((s) => s.contains(praise)),
        hasLength(enabled && done ? 1 : 0),
      );
    }, variant: ios);
  }

  testWidgets('skipped first step cannot earn praise on the last count', (
    tester,
  ) async {
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['split_squat', 'wall_slide']);
    await tester.pump(const Duration(seconds: 1));
    await tapKey(tester, 'change-over-skip');
    expect(run.speaker.said, enabled ? [front] : isEmpty);
    await run.startStep();
    await run.setUpAndPlay();
    expect(
      run.speaker.said.last,
      endsWith(enabled ? '10. Done. $neutral' : '10. Done.'),
    );
    expect(run.speaker.said.join(), isNot(contains(praise)));
  }, variant: ios);

  for (final midCorrection in [false, true]) {
    testWidgets(
      'manual Stop retires busy ${midCorrection ? 'correction' : 'greeting'} before summary',
      (tester) async {
        final speaker = _BusySpeaker();
        final run = CoachingRunDriver(tester, speaker: speaker);
        await run.openExercise();
        await run.start();
        await tester.tap(find.text("I'm set up"));
        await tester.pump();
        const cue = 'Keep your elbows level.';
        if (midCorrection) {
          for (final frame in wallSlideLiveTake) {
            run.source.emit(frame.timestamp, frame);
            if (speaker.playing == cue) break;
          }
          await tester.pump();
        }
        final active = speaker.playing;
        expect(active, midCorrection ? cue : startsWith('Get into position.'));
        await tester.tap(find.text('Stop'));
        await tester.pumpAndSettle();
        expect(speaker.said.join(), isNot(contains(praise)));
        expect(speaker.playing, enabled ? neutral : active);
        expect(speaker.stopped, enabled ? [active] : isEmpty);
        if (enabled) expect(speaker.saidWithoutInterrupting.last, neutral);
      },
      variant: ios,
    );
  }

  testWidgets(
    'automatic completion keeps the final count and never manually stops',
    (tester) async {
      final speaker = _BusySpeaker();
      final run = CoachingRunDriver(tester, speaker: speaker);
      await run.openExercise();
      await run.start();
      await run.setUpAndPlay();
      expect(speaker.playing, endsWith(enabled ? '10. $praise' : '10. Done.'));
      expect(speaker.stopped, isEmpty);
    },
    variant: ios,
  );

  testWidgets(
    'Android keeps ordinary speech even in a Heart build',
    (tester) async {
      final run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide', 'wall_slide']);
      await run.startStep();
      await run.setUpAndPlay();
      await tester.pump(const Duration(seconds: 25));
      expect(run.speaker.said, isNot(contains(reminder)));
      await run.leaveSummary();
      expect(run.speaker.said, isNot(contains(front)));
      await run.startStep();
      await run.setUpAndPlay();
      expect(run.speaker.said.last, endsWith('10. Done.'));
      expect(run.speaker.said.join(), isNot(contains(praise)));
      expect(run.speaker.said, isNot(contains(neutral)));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
