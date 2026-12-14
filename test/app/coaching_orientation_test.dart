import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/coaching_run_driver.dart';
import '../support/test_content.dart';

/// Capture Flutter's actual orientation requests, including any temporary
/// unlocks, while driving the normal app routes with the fake camera.
List<List<String>> _orientations(WidgetTester tester) {
  final requests = <List<String>>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemChrome.setPreferredOrientations') {
      requests.add(List<String>.from(call.arguments as List));
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return requests;
}

void main() {
  const portrait = ['DeviceOrientation.portraitUp'];
  const unlocked = <String>[];

  for (final automatic in [false, true]) {
    final transition = automatic ? 'rest expires' : 'Start now';
    testWidgets('standalone keeps portrait through set 2 ($transition)', (
      tester,
    ) async {
      final requests = _orientations(tester);
      final run = CoachingRunDriver(tester);
      await run.openExercise(sets: 2);
      expect(requests, isEmpty);
      await run.start();
      expect(requests, [portrait]);
      await run.setUpAndPlay();
      expect(run.source.running, isFalse);
      expect(requests, [portrait]);
      if (automatic) {
        for (var second = 0; second < 30; second++) {
          await tester.pump(const Duration(seconds: 1));
        }
        await run.settleLoad();
      } else {
        await run.startNow();
      }
      expect(run.sources, hasLength(2));
      expect(run.source.running, isTrue);
      expect(requests, [
        portrait,
      ], reason: 'disposing set 1 must not unlock set 2');
      await run.play();
      expect(requests, [portrait]);
      await run.leaveSummary();
      expect(requests, [portrait, unlocked]);
    });
  }

  testWidgets('routine owns portrait across change-overs and through Done', (
    tester,
  ) async {
    final requests = _orientations(tester);
    final run = CoachingRunDriver(tester);
    await run.openRoutine(['wall_slide', 'split_squat']);
    expect(requests, [portrait]);
    await run.startStep();
    await run.setUpAndPlay();
    await run.leaveSummary();
    expect(find.text('Exercise 2 of 2'), findsOneWidget);
    expect(requests, [portrait]);
    await run.startStep();
    await run.setUpAndPlay(take: splitSquatLiveTake);
    await tapKey(tester, 'other-side-done');
    await run.leaveSummary();
    expect(find.byKey(const Key('routine-summary-done')), findsOneWidget);
    expect(requests, [portrait]);
    await tapKey(tester, 'routine-summary-done');
    expect(requests, [portrait, unlocked]);
  });

  testWidgets(
    'resume reasserts portrait with the camera paused, Back releases it',
    (tester) async {
      final requests = _orientations(tester);
      final run = CoachingRunDriver(tester);
      await run.openExercise(sets: 2);
      await run.start();
      await run.setUpAndPlay();
      await run.startNow();
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pause-sheet')), findsOneWidget);
      expect(run.source.running, isFalse);
      expect(requests, [portrait, portrait]);
      await tapText(tester, 'Resume');
      expect(find.text('Set up'), findsOneWidget);
      expect(requests, [portrait, portrait]);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(requests, [portrait, portrait, unlocked]);
    },
  );
}
