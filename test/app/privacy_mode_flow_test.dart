/// Privacy mode across a coaching run (M11, D42, D43(h)): the choice made
/// in set 1 holds in set 2 (a new coaching screen and camera source) and in
/// the next run, and delete-all turns it off.
library;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/privacy_mode.dart';
import 'package:posture_coach/features/history/delete_all_data.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../support/accessibility.dart';
import '../support/coaching_run_driver.dart';
import '../support/test_content.dart';

Finder _cover() => find.byKey(const Key('privacy-cover'));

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

void main() {
  testWidgets('turned on in set 1, it covers set 2 and the next run', (
    tester,
  ) async {
    useScreen(tester, tallScreen);
    final settings = InMemorySettingsRepository(completedOnboarding);
    final run = CoachingRunDriver(tester);
    await run.openExercise(
      store: await _twoSetStore(),
      settings: settings,
      sets: 2,
    );
    await run.start();
    final setUp = find.text("I'm set up");
    await tester.ensureVisible(setUp);
    await tester.tap(setUp);
    await tester.pumpAndSettle();
    expect(_cover(), findsNothing);
    await tester.tap(find.text('Skeleton only'));
    await tester.pump();
    expect(_cover(), findsOneWidget);
    await run.play();

    // Set 2: a new screen and camera source.
    await run.leaveSummary();
    await run.startNow();
    expect(run.sources, hasLength(2));
    expect(run.source.running, isTrue);
    expect(_cover(), findsOneWidget);
    await run.play();
    await tapKey(tester, 'choice-About right');
    await run.leaveSummary();

    // The next run of the exercise.
    await run.start();
    await tester.ensureVisible(setUp);
    await tester.tap(setUp);
    await tester.pumpAndSettle();
    expect(_cover(), findsOneWidget);
    expect(await settings.loadPrivacyMode(), isTrue);
  });

  testWidgets('a choice stored before launch is used, and delete-all turns '
      'it off', (tester) async {
    final settings = InMemorySettingsRepository(completedOnboarding);
    await settings.savePrivacyMode(true);
    final run = CoachingRunDriver(tester);
    final container = await run.openExercise(settings: settings);
    expect(await container.read(privacyModeProvider.future), isTrue);
    await container.read(deleteAllDataProvider)();
    expect(await container.read(privacyModeProvider.future), isFalse);
    expect(await settings.loadPrivacyMode(), isFalse);
  });
}
