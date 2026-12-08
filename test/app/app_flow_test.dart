import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/widgets/cards.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/exercise/exercise_screen.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/home/home_screen.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/onboarding_screens.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../support/accessibility.dart';
import '../support/test_content.dart';

const _shoulders = 'Shoulders and upper back';
const _hips = 'Hips and legs';

void main() {
  late HomeContent shipped;
  setUpAll(() async => shipped = await loadHomeContent(testAssetReader()));

  group('disclaimer (ON-1, D43(g))', () {
    testWidgets('first launch: the disclaimer with its safety advice and one '
        'button, which stores the acceptance and goes home', (tester) async {
      final settings = InMemorySettingsRepository();
      final container = await pumpApp(
        tester,
        onboarding: const OnboardingRecord(),
        settings: settings,
      );

      expect(find.byType(DisclaimerScreen), findsOneWidget);
      for (final line in [
        disclaimerTitle,
        disclaimerIntro,
        ...disclaimerPoints,
      ]) {
        expect(find.text(line), findsOneWidget, reason: line);
      }
      expect(find.bySubtype<ButtonStyleButton>(), findsOneWidget);
      // No age check (D43(d)), and the camera explanation waits for the
      // first exercise (ON-3, D28).
      expect(find.textContaining('18'), findsNothing);
      expect(find.textContaining('never stored'), findsNothing);

      await tapText(tester, disclaimerAccept);
      expect(locationOf(container), Routes.home);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(
        await settings.loadOnboarding(),
        const OnboardingRecord(disclaimerAccepted: true),
      );
    });

    /// At home, then sent back to the disclaimer the way "Delete all my
    /// data" does it: the disclaimer fades in under the finger.
    Future<(ProviderContainer, InMemorySettingsRepository)> backToDisclaimer(
      WidgetTester tester,
    ) async {
      final settings = InMemorySettingsRepository(completedOnboarding);
      final container = await pumpApp(tester, settings: settings);
      expect(find.byType(HomeScreen), findsOneWidget);
      await settings.clear();
      container.read(onboardingControllerProvider.notifier).reset();
      await tester.pump();
      return (container, settings);
    }

    testWidgets('a tap during its page transition does not accept it unread', (
      tester,
    ) async {
      final (container, settings) = await backToDisclaimer(tester);
      // Still inside the transition: the 50 ms here must stay shorter than
      // onboardingTransition, or this test stops testing the transition.
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(DisclaimerScreen), findsOneWidget);

      await tester.tap(find.text(disclaimerAccept), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(container.read(onboardingControllerProvider).isComplete, isFalse);
      expect(find.byType(DisclaimerScreen), findsOneWidget);
      expect((await settings.loadOnboarding()).disclaimerAccepted, isFalse);
    });

    testWidgets('a deliberate tap after the transition accepts it', (
      tester,
    ) async {
      final (container, settings) = await backToDisclaimer(tester);
      await tester.pumpAndSettle();
      await tapText(tester, disclaimerAccept);
      expect(locationOf(container), Routes.home);
      expect((await settings.loadOnboarding()).disclaimerAccepted, isTrue);
    });

    testWidgets('acceptance survives a restart', (tester) async {
      final settings = InMemorySettingsRepository();
      await pumpApp(
        tester,
        onboarding: const OnboardingRecord(),
        settings: settings,
      );
      await tapText(tester, disclaimerAccept);

      // A new app start reads the stored record.
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        onboarding: await settings.loadOnboarding(),
        settings: settings,
      );
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    test(
      'the camera-privacy note is stored only after the disclaimer',
      () async {
        final container = ProviderContainer(
          overrides: [
            settingsRepositoryProvider.overrideWithValue(
              InMemorySettingsRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);
        final controller = container.read(
          onboardingControllerProvider.notifier,
        );
        await controller.acknowledgePrivacy();
        expect(
          container.read(onboardingControllerProvider).record,
          const OnboardingRecord(),
        );
        await controller.acceptDisclaimer();
        await controller.acknowledgePrivacy();
        expect(
          container.read(onboardingControllerProvider).record,
          completedOnboarding,
        );
      },
    );
  });

  testWidgets('first launch to coaching: disclaimer, home, expand a card, '
      'exercise screen, Start reaches the coaching route', (tester) async {
    rootBundle.clear();
    final container = await pumpApp(
      tester,
      onboarding: const OnboardingRecord(),
    );
    await tapText(tester, disclaimerAccept);
    await openExerciseFromHome(
      tester,
      bodyPartLabel: _shoulders,
      exerciseId: 'wall_slide',
    );
    expect(locationOf(container), Routes.exercise('wall_slide'));
    await tapKey(tester, 'start_exercise');
    expect(locationOf(container), Routes.coach('wall_slide'));
    expect(find.byType(CoachingScreen), findsOneWidget);
  });

  group('home (D43(b))', () {
    Finder exerciseCard(String id) => find.byKey(ValueKey('exercise_$id'));

    testWidgets('one card per body part, in the data order, all collapsed', (
      tester,
    ) async {
      await pumpApp(tester);
      final labels = [for (final p in shipped.home.bodyParts) p.label];
      expect(labels, [_shoulders, _hips]);
      final top = [for (final l in labels) tester.getTopLeft(find.text(l)).dy];
      expect(top.first, lessThan(top.last));
      expect(find.text('1 exercise'), findsNWidgets(2));
      expect(exerciseCard('wall_slide'), findsNothing);
      expect(exerciseCard('split_squat'), findsNothing);
    });

    testWidgets('tapping a card expands it to its exercises with name, '
        'dosage and camera view; tapping again collapses it', (tester) async {
      await pumpApp(tester);
      await tapText(tester, _shoulders);
      expect(exerciseCard('wall_slide'), findsOneWidget);
      expect(exerciseCard('split_squat'), findsNothing);
      for (final text in ['Wall slide', '1 set of 10 reps', 'Front view']) {
        expect(
          find.descendant(
            of: exerciseCard('wall_slide'),
            matching: find.text(text),
          ),
          findsOneWidget,
          reason: text,
        );
      }

      await tapText(tester, _hips);
      for (final text in [
        'Split squat',
        '1 set of 10 reps on each side',
        'Side view',
      ]) {
        expect(
          find.descendant(
            of: exerciseCard('split_squat'),
            matching: find.text(text),
          ),
          findsOneWidget,
          reason: text,
        );
      }

      await tapText(tester, _shoulders);
      expect(exerciseCard('wall_slide'), findsNothing);
      expect(exerciseCard('split_squat'), findsOneWidget);
    });

    testWidgets('an expanded card stays expanded after scrolling out of '
        'view and back (large text, small phone)', (tester) async {
      useScreen(tester, smallPhone, textScale: 3);
      await pumpApp(tester);
      await scrollAndTap(tester, find.text(_shoulders));
      await scrollAndTap(tester, find.text(_hips));
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        exerciseCard('split_squat'),
        300,
        scrollable: list,
        maxScrolls: 300,
      );
      await tester.pumpAndSettle();
      // The shoulders card is out of the lazy list's build range now.
      expect(find.text(_shoulders), findsNothing);
      await tester.scrollUntilVisible(
        exerciseCard('wall_slide'),
        -300,
        scrollable: list,
        maxScrolls: 300,
      );
      await tester.pumpAndSettle();
      expect(exerciseCard('wall_slide'), findsOneWidget);
    });

    group('Last time line (HO-1)', () {
      Finder lastTimeIn(String id) => find.descendant(
        of: exerciseCard(id),
        matching: find.textContaining(RegExp('^(Last time|Not done)')),
      );

      String lastTimeOf(WidgetTester tester, String id) =>
          tester.widget<Text>(lastTimeIn(id)).data!;

      testWidgets('an exercise never done says so', (tester) async {
        await pumpApp(tester);
        await tapText(tester, _shoulders);
        await tapText(tester, _hips);
        expect(lastTimeOf(tester, 'wall_slide'), 'Not done yet');
        expect(lastTimeOf(tester, 'split_squat'), 'Not done yet');
      });

      testWidgets('reads the latest entry of that exercise, finished or '
          'not, as its date and reps without a form cue', (tester) async {
        final store = InMemoryUserDataStore();
        await storeRun(store, 'wall_slide', at: DateTime(2026, 11, 20, 9));
        // The later run was left early: it still counts, as in History.
        await store.exerciseHistory.startEntry(
          testSet(
            'wall_slide',
            at: DateTime(2026, 11, 22, 18),
            flags: const [
              [],
              ['elbows_off_wall'],
              [],
            ],
          ),
        );
        await storeRun(store, 'split_squat', at: DateTime(2026, 11, 25, 9));
        await pumpApp(tester, store: store);
        await tapText(tester, _shoulders);
        await tapText(tester, _hips);
        expect(
          lastTimeOf(tester, 'wall_slide'),
          'Last time: 22 Nov \u00b7 2 of 3 reps without a form cue',
        );
        expect(
          lastTimeOf(tester, 'split_squat'),
          'Last time: 25 Nov \u00b7 2 of 2 reps without a form cue',
        );
      });

      testWidgets('is the last part of the card\'s label, spoken without '
          'the dot', (tester) async {
        final handle = tester.ensureSemantics();
        final store = InMemoryUserDataStore();
        await storeRun(store, 'wall_slide', at: DateTime(2026, 11, 20, 9));
        await pumpApp(tester, store: store);
        await tapText(tester, _shoulders);
        expect(
          find.bySemanticsLabel(
            'Wall slide. 1 set of 10 reps. Front view. '
            'Last time: 20 Nov, 2 of 2 reps without a form cue.',
          ),
          findsOneWidget,
        );
        handle.dispose();
      });

      testWidgets('changes when a newer run is saved (the entries are read '
          'again, as after a coaching run)', (tester) async {
        final store = InMemoryUserDataStore();
        await storeRun(store, 'wall_slide', at: DateTime(2026, 11, 20, 9));
        final container = await pumpApp(tester, store: store);
        await tapText(tester, _shoulders);
        expect(
          lastTimeOf(tester, 'wall_slide'),
          'Last time: 20 Nov \u00b7 2 of 2 reps without a form cue',
        );

        await store.exerciseHistory.startEntry(
          testSet(
            'wall_slide',
            at: DateTime(2026, 12, 6, 9),
            flags: const [
              [],
              [],
              [],
              ['x'],
            ],
          ),
        );
        container.invalidate(exerciseEntriesProvider);
        await tester.pumpAndSettle();
        expect(
          lastTimeOf(tester, 'wall_slide'),
          'Last time: 6 Dec \u00b7 3 of 4 reps without a form cue',
        );
      });

      testWidgets('no line when the database could not be opened, so the '
          'empty history is not read as "Not done yet"', (tester) async {
        await pumpApp(tester, stored: const StoredAtStart(notSaved: true));
        await tapText(tester, _shoulders);
        expect(exerciseCard('wall_slide'), findsOneWidget);
        expect(lastTimeIn('wall_slide'), findsNothing);
      });

      testWidgets('no line while the history cannot be read, rather than '
          'a "Not done yet" that may be wrong', (tester) async {
        await pumpApp(
          tester,
          overrides: [
            exerciseEntriesProvider.overrideWith(
              (ref) => throw StateError('unreadable'),
            ),
          ],
        );
        await tapText(tester, _shoulders);
        expect(exerciseCard('wall_slide'), findsOneWidget);
        expect(lastTimeIn('wall_slide'), findsNothing);
      });
    });

    testWidgets('the dosage shows the stored set level (D30)', (tester) async {
      final store = InMemoryUserDataStore();
      await store.exerciseHistory.saveSetLevel('wall_slide', SetLevel(sets: 2));
      await pumpApp(tester, store: store);
      await tapText(tester, _shoulders);
      expect(find.text('2 sets of 10 reps'), findsOneWidget);
    });

    testWidgets('the app bar opens History and About; there is no "Not sure '
        'where to start?" (D43(c))', (tester) async {
      final container = await pumpApp(tester);
      expect(find.byTooltip('History'), findsOneWidget);
      expect(find.byTooltip('About'), findsOneWidget);
      expect(find.textContaining('Not sure'), findsNothing);
      await tester.tap(find.byTooltip('History'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.history);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('About'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.about);
    });

    testWidgets('says so when the database could not be opened', (
      tester,
    ) async {
      await pumpApp(tester, stored: const StoredAtStart(notSaved: true));
      expect(find.byKey(const ValueKey('not_saved')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester);
      expect(find.byKey(const ValueKey('not_saved')), findsNothing);
    });
  });

  group('exercise screen (D42, HE-2)', () {
    for (final (id, bodyPart) in [
      ('wall_slide', _shoulders),
      ('split_squat', _hips),
    ]) {
      testWidgets('$id: name, view and body part, works and watches for, '
          'the stop note (D30, HO-2) and Start; setup steps and learn note '
          'behind "Setup and how it\'s coached"', (tester) async {
        useScreen(tester, tallScreen);
        await pumpApp(tester);
        await openExerciseFromHome(
          tester,
          bodyPartLabel: bodyPart,
          exerciseId: id,
        );
        final exercise = shipped.exercises.exercises[id]!;
        final learn = exercise.learn!;
        final view = exercise.cameraView == CameraView.front
            ? 'Front view'
            : 'Side view';
        for (final text in [
          shipped.catalogue.exercises[id]!.name,
          '$view · $bodyPart',
          learn.works.join(', '),
          [for (final m in learn.mistakes) m.text].join(', '),
          learn.stop,
        ]) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        // The stop note is never behind a tap: it is on the page as built.
        expect(find.byKey(const ValueKey('stop_note')), findsOneWidget);
        expect(find.byKey(const ValueKey('start_exercise')), findsOneWidget);
        // D52: no set offer.
        expect(find.byKey(const ValueKey('set_offer')), findsNothing);

        await tapKey(tester, 'open_setup');
        final sheet = find.byKey(const ValueKey('setup_sheet'));
        for (final text in [
          ...exercise.setup.steps,
          ...learn.works,
          for (final m in learn.mistakes) m.text,
        ]) {
          expect(
            find.descendant(of: sheet, matching: find.text(text)),
            findsOneWidget,
            reason: text,
          );
        }
        await tapText(tester, 'Done');
        expect(sheet, findsNothing);
        // The stop note stays on the page.
        expect(find.byKey(const ValueKey('stop_note')), findsOneWidget);
      });
    }

    testWidgets('the split squat says nothing about a right-side cue (D29)', (
      tester,
    ) async {
      useScreen(tester, tallScreen);
      await pumpApp(tester);
      await openExerciseFromHome(
        tester,
        bodyPartLabel: _hips,
        exerciseId: 'split_squat',
      );
      expect(
        find.textContaining(RegExp(r'\bright\b', caseSensitive: false)),
        findsNothing,
      );
    });
  });

  group('content gate (D19)', () {
    testWidgets('release build: placeholder content stops at home', (
      tester,
    ) async {
      await pumpApp(tester, assets: placeholderHomeContent());
      expect(find.text('Content not ready'), findsOneWidget);
      expect(find.byType(BodyPartCard), findsNothing);
    });

    testWidgets('release build: the shipped content runs with no banner', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.text(_shoulders), findsOneWidget);
      expect(find.textContaining('PLACEHOLDER'), findsNothing);
    });

    testWidgets('debug build: placeholder content runs with a banner', (
      tester,
    ) async {
      await pumpApp(
        tester,
        assets: placeholderHomeContent(),
        allowPlaceholder: true,
      );
      expect(find.text(_shoulders), findsOneWidget);
      expect(find.textContaining('PLACEHOLDER CONTENT'), findsOneWidget);
    });

    final failures = <String, Map<String, String?>>{
      'a missing home catalogue': {homePath: null},
      'a malformed home catalogue': {homePath: '{"bodyParts": 3'},
      'a missing exercise catalogue': {exerciseCataloguePath: null},
      'a missing exercise index': {'assets/exercises/rule_table.json': null},
      'a malformed exercise file': {'assets/exercises/wall_slide.json': '{}'},
    };
    for (final MapEntry(key: what, value: overrides) in failures.entries) {
      for (final debug in [false, true]) {
        testWidgets('${debug ? 'debug' : 'release'} build: $what is a hard '
            'stop, with no way to an exercise', (tester) async {
          final container = await pumpApp(
            tester,
            assets: testAssetReader(overrides),
            allowPlaceholder: debug,
          );
          expect(find.text("The app can't continue"), findsOneWidget);
          expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
          routerOf(container).go(Routes.exercise('wall_slide'));
          await tester.pumpAndSettle();
          expect(find.byType(ExerciseScreen), findsNothing);
          expect(locationOf(container), Routes.home);
        });
      }
    }
  });
}
