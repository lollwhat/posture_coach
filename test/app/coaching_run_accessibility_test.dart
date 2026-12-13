/// Accessibility of the coaching setup and live steps (M11) and the M9 set
/// summary and rest screens (NF-8): tap targets, labels and contrast; large
/// text on a small phone; the rep row and the rep count read as one item.
///
/// These checks cannot replace a VoiceOver pass on the iPhone.
library;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/user_data_store.dart';

import '../support/accessibility.dart';
import '../support/coaching_run_driver.dart';
import '../support/test_content.dart';

Future<InMemoryUserDataStore> _twoSetStore() async {
  final store = InMemoryUserDataStore();
  await storeRun(
    store,
    'wall_slide',
    at: DateTime(2026, 12, 1),
    rating: FeelRating.aboutRight,
  );
  return store;
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// "I'm set up", then the recorded take up to the first form cue: the live
/// step with a cue card, the rep ring part filled and, in a two-set run,
/// the set line.
Future<void> _liveWithFormCue(CoachingRunDriver run) async {
  final tester = run.tester;
  final setUp = find.text("I'm set up");
  await tester.ensureVisible(setUp);
  await tester.tap(setUp);
  await tester.pump();
  for (final f in wallSlideLiveTake) {
    run.source.emit(f.timestamp, f);
    await tester.pump();
    if (_key('form-cue').evaluate().isNotEmpty) return;
  }
  fail('the take never showed a form cue');
}

/// A screen in scope: how to get there, and the controls a user needs on
/// it. The pain note is text, not a control: `expectPageReadable` checks it
/// is not cut off, and the flow test that it is shown.
typedef _Screen = ({
  Future<void> Function(CoachingRunDriver run) open,
  List<Finder> controls,
});

final _screens = <String, _Screen>{
  'setup step': (
    open: (run) async {
      await run.openExercise();
      await run.start();
    },
    controls: [find.text("I'm set up")],
  ),
  'live step, getting ready': (
    open: (run) async {
      await run.openExercise();
      await run.start();
      final setUp = find.text("I'm set up");
      await run.tester.ensureVisible(setUp);
      await run.tester.tap(setUp);
      await run.tester.pumpAndSettle();
      expect(_key('framing-prompt'), findsOneWidget);
    },
    controls: [find.text('Stop'), find.text('Skeleton only')],
  ),
  'live step, form cue, set 1 of 2': (
    open: (run) async {
      await run.openExercise(store: await _twoSetStore(), sets: 2);
      await run.start();
      await _liveWithFormCue(run);
      expect(find.text('Set 1 of 2'), findsOneWidget);
    },
    controls: [find.text('Stop'), find.text('Skeleton only')],
  ),
  'set summary, set 1 of 2': (
    open: (run) async {
      await run.openExercise(store: await _twoSetStore(), sets: 2);
      await run.start();
      await run.setUpAndPlay();
    },
    // D58: the rest runs on this summary, with Back to leave.
    controls: [_key('summary-done'), find.byType(BackButton)],
  ),
  'final summary': (
    open: (run) async {
      await run.openExercise();
      await run.start();
      await run.setUpAndPlay();
    },
    controls: [_key('summary-done')],
  ),
  'final summary with set comparison': (
    open: (run) async {
      await run.openExercise(store: await _twoSetStore(), sets: 2);
      await run.start();
      await run.setUpAndPlay();
      await run.startNow();
      await run.play();
    },
    controls: [_key('summary-done')],
  ),
};

void main() {
  group('tap targets, labels and contrast (NF-8)', () {
    for (final MapEntry(key: name, value: screen) in _screens.entries) {
      testWidgets(
        name,
        (tester) async {
          useScreen(tester, tallScreen);
          await screen.open(CoachingRunDriver(tester));
          for (final control in screen.controls) {
            expect(control, findsOneWidget);
          }
          await expectMeetsGuidelines(tester);
        },
        variant: TargetPlatformVariant({
          TargetPlatform.iOS,
          TargetPlatform.android,
        }),
      );
    }
  });

  group('large text on a small phone (NF-8)', () {
    for (final scale in [1.0, 2.0, 3.0]) {
      for (final MapEntry(key: name, value: screen) in _screens.entries) {
        testWidgets('$name at text scale $scale', (tester) async {
          // Reached at the default size, then the text grows: the test
          // helpers that open an exercise from home tap at the default
          // size. Each step, the live one included (M11 PR 2), is checked
          // at the large size as its own screen here.
          useScreen(tester, smallPhone);
          await screen.open(CoachingRunDriver(tester));
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pumpAndSettle();
          await expectPageReadable(tester);
          if (name == 'set summary, set 1 of 2') {
            await expectReachable(tester, find.text('For the next set'));
            await expectReachable(tester, find.text('On 3 reps (7, 8 and 9)'));
          }
          if (name == 'final summary with set comparison') {
            await expectReachable(tester, _key('pain-note'));
            await expectReachable(tester, find.text('Reps without a form cue'));
            await expectReachable(tester, find.text('Set 1, 7 of 10 reps'));
            await expectReachable(tester, find.text('Set 2, 7 of 10 reps'));
            await expectReachable(
              tester,
              find.text('Set 2, cue on 3 of 10 reps'),
            );
          }
          for (final control in screen.controls) {
            await expectReachable(tester, control);
          }
          if (name.startsWith('live step')) {
            // The count is pinned: wholly on screen, also with the part
            // above it scrolled to its end (developer's decision, 6 Dec).
            final screenRect = Offset.zero & smallPhone;
            final scrollable = find.byType(Scrollable).first;
            final position = tester.state<ScrollableState>(scrollable).position;
            for (final at in [0.0, position.maxScrollExtent]) {
              position.jumpTo(at);
              await tester.pump();
              final ring = tester.getRect(_key('rep-counter'));
              expect(
                screenRect.intersect(ring),
                ring,
                reason: 'count off screen at scroll $at',
              );
              expect(_key('count').hitTestable(), findsOneWidget);
            }
          }
        });
      }
    }
  });

  testWidgets('the live step reads the rep count as one item, and Stop and '
      'the privacy toggle by their words', (tester) async {
    useScreen(tester, tallScreen);
    final handle = tester.ensureSemantics();
    final run = CoachingRunDriver(tester);
    await _screens['live step, form cue, set 1 of 2']!.open(run);
    final count = tester.widget<Text>(_key('count')).data;
    final reps = find.bySemanticsLabel('$count of 10 reps');
    expect(reps, findsOneWidget);
    expect(
      tester.getSemantics(reps).flagsCollection.isLiveRegion,
      isTrue,
      reason: 'a new rep is announced',
    );
    // The ring's numbers are not read one by one.
    expect(find.bySemanticsLabel('of 10'), findsNothing);
    expect(find.bySemanticsLabel('Stop'), findsOneWidget);
    expect(find.bySemanticsLabel('Skeleton only'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('set comparison reads each set number with its count', (
    tester,
  ) async {
    useScreen(tester, tallScreen);
    final handle = tester.ensureSemantics();
    await _screens['final summary with set comparison']!.open(
      CoachingRunDriver(tester),
    );
    expect(find.bySemanticsLabel('Reps without a form cue'), findsOneWidget);
    expect(find.bySemanticsLabel('Set 1, 7 of 10 reps'), findsOneWidget);
    expect(find.bySemanticsLabel('Set 2, 7 of 10 reps'), findsOneWidget);
    expect(find.bySemanticsLabel('Previous focus'), findsOneWidget);
    expect(find.bySemanticsLabel('Set 1, cue on 3 of 10 reps'), findsOneWidget);
    expect(find.bySemanticsLabel('Set 2, cue on 3 of 10 reps'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the rep row is one item for a screen reader, and the rest '
      'on the summary says what starts and when (D58)', (tester) async {
    useScreen(tester, tallScreen);
    final handle = tester.ensureSemantics();
    final run = CoachingRunDriver(tester);
    await _screens['set summary, set 1 of 2']!.open(run);
    expect(find.bySemanticsLabel('For the next set'), findsOneWidget);
    expect(find.bySemanticsLabel('On 3 reps (7, 8 and 9)'), findsOneWidget);
    expect(
      find.bySemanticsLabel('10 reps. Form cue on reps 7, 8 and 9.'),
      findsOneWidget,
    );
    // The markers' numbers are not read one by one.
    expect(find.bySemanticsLabel('7'), findsNothing);
    expect(find.bySemanticsLabel('Set 2 of 2 starts in 0:30'), findsOneWidget);
    expect(find.bySemanticsLabel('0:30'), findsNothing);
    handle.dispose();
  });
}
