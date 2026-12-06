/// Accessibility of the coaching setup step (M11) and the M9 set summary
/// and rest screens (NF-8): tap
/// targets, labels and contrast; large text on a small phone; the rep row
/// read as one item.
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
  final id = await storeRun(
    store,
    'wall_slide',
    at: DateTime(2026, 12, 1),
    rating: FeelRating.aboutRight,
  );
  await store.exerciseHistory.saveSetLevel(
    'wall_slide',
    SetLevel(sets: 2, offerAnsweredAfter: id),
  );
  return store;
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// Taps [key] on a lazily built list, scrolling until it is built.
Future<void> _scrollAndTapKey(WidgetTester tester, String key) async {
  final finder = _key(key);
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 200);
  }
  await tapKey(tester, key);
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
  'set summary, set 1 of 2': (
    open: (run) async {
      await run.openExercise(store: await _twoSetStore());
      await run.start();
      await run.setUpAndPlay();
    },
    controls: [_key('summary-done')],
  ),
  'rest': (
    open: (run) async {
      await run.openExercise(store: await _twoSetStore());
      await run.start();
      await run.setUpAndPlay();
      await _scrollAndTapKey(run.tester, 'summary-done');
    },
    controls: [_key('rest-start-now'), find.byType(BackButton)],
  ),
  'final summary, rated': (
    open: (run) async {
      await run.openExercise();
      await run.start();
      await run.setUpAndPlay();
      await _scrollAndTapKey(run.tester, 'choice-About right');
    },
    controls: [
      _key('choice-Too easy'),
      _key('choice-About right'),
      _key('choice-Too hard'),
      _key('summary-done'),
    ],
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
          // Reached at the default size, then the text grows: the live step
          // on the way has its own open large-text item (progress.md, NF-8
          // pass; M11 PR 2).
          useScreen(tester, smallPhone);
          await screen.open(CoachingRunDriver(tester));
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pumpAndSettle();
          await expectPageReadable(tester);
          for (final control in screen.controls) {
            await expectReachable(tester, control);
          }
        });
      }
    }
  });

  testWidgets('the rep row is one item for a screen reader, and the rest '
      'timer says the time left', (tester) async {
    useScreen(tester, tallScreen);
    final handle = tester.ensureSemantics();
    final run = CoachingRunDriver(tester);
    await _screens['set summary, set 1 of 2']!.open(run);
    expect(
      find.bySemanticsLabel('10 reps. Form cue on reps 7, 8 and 9.'),
      findsOneWidget,
    );
    // The markers' numbers are not read one by one.
    expect(find.bySemanticsLabel('7'), findsNothing);
    await tapKey(tester, 'summary-done');
    expect(find.bySemanticsLabel('Rest timer, 0:30 left'), findsOneWidget);
    expect(find.bySemanticsLabel('0:30'), findsNothing);
    handle.dispose();
  });
}
