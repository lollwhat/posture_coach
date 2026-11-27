import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/intake/content_screens.dart';
import 'package:posture_coach/features/intake/intake_controller.dart';
import 'package:posture_coach/features/intake/intake_screen.dart';
import 'package:posture_coach/features/intake/professional_advice_screen.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/onboarding_screens.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/features/programme/programme_screen.dart';

import '../support/test_content.dart';

bool _enabled(WidgetTester tester, String label) =>
    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, label))
        .onPressed !=
    null;

void main() {
  group('onboarding', () {
    testWidgets('one welcome page with the disclaimer and age leads to '
        'intake, and the acceptance is stored (ON-1, ON-2, D28)', (
      tester,
    ) async {
      final settings = InMemorySettingsRepository();
      final container = await pumpApp(
        tester,
        onboarding: const OnboardingRecord(),
        settings: settings,
      );

      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.textContaining('does not diagnose, treat'), findsOneWidget);
      expect(find.textContaining('18 or older'), findsWidgets);
      // The camera explanation waits for the first exercise (ON-3, D28).
      expect(find.textContaining('never stored'), findsNothing);
      await tapText(tester, "I'm 18 or older and I accept");

      expect(locationOf(container), Routes.intake);
      expect(find.byType(IntakeScreen), findsOneWidget);
      expect(
        await settings.loadOnboarding(),
        const OnboardingRecord(disclaimerAccepted: true, adultConfirmed: true),
      );
    });

    testWidgets('under 18 ends onboarding with an explanation and no way on '
        '(ON-2)', (tester) async {
      final settings = InMemorySettingsRepository();
      final container = await pumpApp(
        tester,
        onboarding: const OnboardingRecord(),
        settings: settings,
      );
      await tapText(tester, "I'm under 18");

      expect(find.byType(UnderAgeScreen), findsOneWidget);
      expect(find.textContaining('aged 18 or older'), findsOneWidget);
      expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
      for (final path in allRoutePaths(container)) {
        routerOf(container).go(path);
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.underAge, reason: path);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(UnderAgeScreen), findsOneWidget);
      final stored = await settings.loadOnboarding();
      expect(stored.adultConfirmed, isFalse);
      expect(stored.disclaimerAccepted, isFalse);
    });

    /// Onboarded and at the intake, then sent back to the welcome page the
    /// way "Delete all my data" does it: the welcome page fades in under
    /// the finger.
    Future<(ProviderContainer, InMemorySettingsRepository)> backToWelcome(
      WidgetTester tester,
    ) async {
      final settings = InMemorySettingsRepository(completedOnboarding);
      final container = await pumpApp(tester, settings: settings);
      expect(find.byType(IntakeScreen), findsOneWidget);
      await settings.clear();
      container.read(onboardingControllerProvider.notifier).reset();
      await tester.pump();
      return (container, settings);
    }

    testWidgets('a tap on the welcome page during its page transition does '
        'not end onboarding (ON-2)', (tester) async {
      final (container, settings) = await backToWelcome(tester);
      // Still inside the transition: the 50 ms here must stay shorter than
      // onboardingTransition, or this test stops testing the transition.
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(WelcomeScreen), findsOneWidget);

      await tester.tap(find.text("I'm under 18"), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(container.read(onboardingControllerProvider).underAge, isFalse);
      expect(find.byType(UnderAgeScreen), findsNothing);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect((await settings.loadOnboarding()).adultConfirmed, isFalse);
    });

    testWidgets('a deliberate tap on "I\'m under 18" after the transition '
        'ends onboarding (ON-2)', (tester) async {
      final (container, settings) = await backToWelcome(tester);
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget);

      await tapText(tester, "I'm under 18");

      expect(container.read(onboardingControllerProvider).underAge, isTrue);
      expect(find.byType(UnderAgeScreen), findsOneWidget);
      expect(find.textContaining('aged 18 or older'), findsOneWidget);
      expect((await settings.loadOnboarding()).adultConfirmed, isFalse);
    });

    testWidgets('acceptance survives a restart', (tester) async {
      final settings = InMemorySettingsRepository();
      await pumpApp(
        tester,
        onboarding: const OnboardingRecord(),
        settings: settings,
      );
      await tapText(tester, "I'm 18 or older and I accept");

      // A new app start reads the stored record.
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        onboarding: await settings.loadOnboarding(),
        settings: settings,
      );
      expect(find.byType(IntakeScreen), findsOneWidget);
    });

    testWidgets('a record stored before D28 with only the disclaimer '
        'accepted opens the welcome page again', (tester) async {
      await pumpApp(
        tester,
        onboarding: const OnboardingRecord(disclaimerAccepted: true),
      );
      expect(find.byType(WelcomeScreen), findsOneWidget);
    });

    test('the camera-privacy note is stored only after onboarding', () async {
      final container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            InMemorySettingsRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(onboardingControllerProvider.notifier);
      await controller.acknowledgePrivacy();
      expect(
        container.read(onboardingControllerProvider).record,
        const OnboardingRecord(),
      );
      await controller.acceptAsAdult();
      await controller.acknowledgePrivacy();
      expect(
        container.read(onboardingControllerProvider).record,
        completedOnboarding,
      );
    });
  });

  group('intake', () {
    testWidgets('regions come from the data; none or a third cannot be '
        'chosen (IQ-1)', (tester) async {
      final container = await pumpApp(tester);
      for (final label in [
        'Test shoulders',
        'Test hips',
        'Test third region',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(_enabled(tester, 'Continue'), isFalse);

      await tapKey(tester, 'region_shoulders');
      expect(_enabled(tester, 'Continue'), isTrue);
      await tapKey(tester, 'region_hips');
      await tapKey(tester, 'region_third');
      expect(container.read(intakeControllerProvider).regions, {
        'shoulders',
        'hips',
      });
      // Nor through the controller directly.
      container.read(intakeControllerProvider.notifier).toggleRegion('third');
      expect(container.read(intakeControllerProvider).regions, hasLength(2));

      await tapKey(tester, 'region_shoulders');
      await tapKey(tester, 'region_hips');
      expect(_enabled(tester, 'Continue'), isFalse);
      container.read(intakeControllerProvider.notifier).submitRegions();
      await tester.pumpAndSettle();
      expect(container.read(intakeControllerProvider).step, IntakeStep.regions);
    });

    testWidgets('red-flag questions are asked one at a time in data order, '
        'urgent first, before any other question (IQ-2, D27)', (tester) async {
      final container = await pumpApp(tester);
      await tapKey(tester, 'region_shoulders');
      await tapText(tester, 'Continue');

      expect(find.text('Question 1 of 3'), findsOneWidget);
      expect(find.text('Test safety question 1'), findsOneWidget);
      expect(find.text('Test safety question 2'), findsNothing);
      expect(find.text('Test time question'), findsNothing);
      expect(find.textContaining('emphasis question'), findsNothing);
      // Answering is the step: there is no button to skip ahead.
      expect(find.text('Continue'), findsNothing);
      expect(find.text('View my programme'), findsNothing);

      // A later question cannot be answered first.
      final controller = container.read(intakeControllerProvider.notifier)
        ..answerRedFlag('rf3', yes: true);
      await tester.pumpAndSettle();
      expect(container.read(intakeControllerProvider).redFlagAnswers, isEmpty);
      // Submitting with unanswered red flags goes nowhere.
      controller.submit();
      await tester.pumpAndSettle();
      expect(find.text('Test time question'), findsNothing);

      await tapKey(tester, 'rf1_no');
      expect(find.text('Question 2 of 3'), findsOneWidget);
      expect(find.text('Test safety question 2'), findsOneWidget);
      await tapKey(tester, 'rf2_no');
      expect(find.text('Test safety question 3'), findsOneWidget);
      expect(find.text('Test time question'), findsNothing);
      await tapKey(tester, 'rf3_no');
      expect(find.text('Test time question'), findsOneWidget);
      expect(container.read(intakeControllerProvider).redFlagAnswers, {
        'rf1': false,
        'rf2': false,
        'rf3': false,
      });
    });

    testWidgets('only the selected regions get emphasis questions, and a '
        'complete intake gives the programme (IQ-3, IQ-4, RE-2)', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      await tapKey(tester, 'region_shoulders');
      await tapKey(tester, 'region_hips');
      await tapText(tester, 'Continue');
      await answerRedFlagsNo(tester);

      expect(find.text('Test shoulders emphasis question'), findsOneWidget);
      expect(find.text('Test hips emphasis question'), findsOneWidget);
      expect(find.text('Test third emphasis question'), findsNothing);
      expect(find.text('Long session'), findsOneWidget);
      expect(_enabled(tester, 'View my programme'), isFalse);

      await tapKey(tester, 'time_long');
      await tapKey(tester, 'shoulders_more_yes');
      expect(_enabled(tester, 'View my programme'), isFalse);
      await tapKey(tester, 'hips_more_no');
      await tapText(tester, 'View my programme');

      expect(locationOf(container), Routes.programme);
      expect(find.byType(ProgrammeScreen), findsOneWidget);
      expect(find.text('Test wall slide'), findsOneWidget);
      // 2 base sets plus the set the emphasis rule added.
      expect(find.text('3 × 8 reps'), findsOneWidget);
      expect(find.text('Because you said shoulders.'), findsOneWidget);
      expect(
        find.text('Because you said yes to more shoulders work.'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Test split squat'), 200);
      expect(find.text('3 × 20 second hold each side'), findsOneWidget);
      expect(find.text('Because you said hips.'), findsOneWidget);
      expect(find.byType(PlaceholderContentBanner), findsNothing);

      final programme = container.read(intakeControllerProvider).programme!;
      expect(programme.ruleTableVersion, 'test-rules-1');
      for (final e in programme.exercises) {
        expect(e.reason.trim(), isNotEmpty);
      }
    });

    testWidgets('back returns to the previous page and keeps the answers', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      await tapKey(tester, 'region_hips');
      await tapText(tester, 'Continue');
      await tapKey(tester, 'rf1_no');
      // Back asks the previous red-flag question again.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Test safety question 1'), findsOneWidget);
      expect(container.read(intakeControllerProvider).redFlagAnswers, isEmpty);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Test hips'), findsOneWidget);
      expect(container.read(intakeControllerProvider).regions, {'hips'});

      // From the questions page, back returns to the last red-flag question.
      await tapText(tester, 'Continue');
      await answerRedFlagsNo(tester);
      await tapKey(tester, 'time_long');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Test safety question 3'), findsOneWidget);
      final state = container.read(intakeControllerProvider);
      expect(state.redFlagAnswers, {'rf1': false, 'rf2': false});
      expect(state.answers, {'time': 'long'});

      // With every other answer already given, a "no" again still leads to
      // the questions page and "View my programme", not straight to a
      // programme (D27).
      await tapKey(tester, 'rf3_no');
      await tapKey(tester, 'hips_more_no');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tapKey(tester, 'rf3_no');
      expect(find.text('Test time question'), findsOneWidget);
      expect(container.read(intakeControllerProvider).result, isNull);
      await tapText(tester, 'View my programme');
      expect(find.byType(ProgrammeScreen), findsOneWidget);
    });

    for (final (index, MapEntry(key: id, value: level))
        in testRedFlagLevels.entries.indexed) {
      testWidgets('a "yes" to the $level question ends the intake at once '
          'with the $level advice and no programme (IQ-2, NF-7, D27)', (
        tester,
      ) async {
        final container = await pumpApp(tester);
        await tapKey(tester, 'region_shoulders');
        await tapText(tester, 'Continue');
        for (final earlier in testRedFlagLevels.keys.take(index)) {
          await tapKey(tester, '${earlier}_no');
        }
        await tapKey(tester, '${id}_yes');

        expect(locationOf(container), Routes.professionalAdvice);
        expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
        expect(find.byKey(ValueKey('advice_$level')), findsOneWidget);
        expect(find.text(testAdviceTitle(level)), findsOneWidget);
        expect(find.text('Test advice text for $level.'), findsOneWidget);
        expect(
          find.textContaining('No programme has been created'),
          findsOneWidget,
        );
        for (final other in testRedFlagLevels.values) {
          if (other != level) {
            expect(find.text(testAdviceTitle(other)), findsNothing);
          }
        }
        final state = container.read(intakeControllerProvider);
        expect(state.result, isA<ProfessionalAdvice>());
        expect((state.result! as ProfessionalAdvice).level.name, level);
        // The later questions were never asked.
        expect(
          state.redFlagAnswers.keys,
          testRedFlagLevels.keys.take(index + 1),
        );
        expect(state.programme, isNull);
      });
    }

    testWidgets('an all-"no" intake ends with exercise guidance that does not '
        'imply medical clearance (D27)', (tester) async {
      await pumpApp(tester);
      await tapKey(tester, 'region_shoulders');
      await tapText(tester, 'Continue');
      await answerRedFlagsNo(tester);
      await tapKey(tester, 'time_long');
      await tapKey(tester, 'shoulders_more_no');
      await tapText(tester, 'View my programme');
      expect(find.byType(ProgrammeScreen), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('not medical advice'),
        200,
      );
      expect(find.textContaining('general exercise guidance'), findsOneWidget);
    });

    testWidgets('exercises without coaching data are not offered (D16)', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      await tapKey(tester, 'region_hips');
      await tapKey(tester, 'region_third');
      await tapText(tester, 'Continue');
      await answerRedFlagsNo(tester);
      await tapKey(tester, 'time_long');
      await tapKey(tester, 'hips_more_no');
      await tapKey(tester, 'third_more_no');
      await tapText(tester, 'View my programme');

      expect(find.text('Test split squat'), findsOneWidget);
      expect(find.text('Test uncoachable move'), findsNothing);
      expect(
        container
            .read(intakeControllerProvider)
            .programme!
            .omittedWithoutCoaching,
        ['no_coaching'],
      );
      await tester.scrollUntilVisible(
        find.textContaining("can't coach them yet"),
        200,
      );
    });
  });

  group('placeholder guard (D19)', () {
    final placeholderVariants = {
      'questionnaire': testAssetReader({
        questionnairePath: jsonEncode(
          testQuestionnaireJson(status: 'placeholder'),
        ),
        rulesPath: jsonEncode(testRulesJson()),
      }),
      'rule table': testAssetReader({
        questionnairePath: jsonEncode(testQuestionnaireJson()),
        rulesPath: jsonEncode(testRulesJson(status: 'placeholder')),
      }),
    };

    for (final MapEntry(key: what, value: assets)
        in placeholderVariants.entries) {
      testWidgets('release build: a placeholder $what stops intake', (
        tester,
      ) async {
        final container = await pumpApp(tester, assets: assets);
        expect(find.text('Content not ready'), findsOneWidget);
        expect(find.byType(IntakeScreen), findsNothing);
        expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
        // The controller refuses too.
        expect(
          () => container
              .read(intakeControllerProvider.notifier)
              .toggleRegion('shoulders'),
          throwsStateError,
        );
        expect(container.read(intakeControllerProvider).regions, isEmpty);
      });

      testWidgets('debug build: a placeholder $what runs with a banner', (
        tester,
      ) async {
        await pumpApp(tester, assets: assets, allowPlaceholder: true);
        expect(find.byType(IntakeScreen), findsOneWidget);
        expect(find.byType(PlaceholderContentBanner), findsOneWidget);
        expect(find.textContaining('PLACEHOLDER CONTENT'), findsOneWidget);
      });
    }

    testWidgets('release build: the shipped content runs intake with no '
        'banner, so a normal or profile build is not blocked (D19)', (
      tester,
    ) async {
      await pumpApp(tester, assets: testAssetReader());
      expect(find.text('Content not ready'), findsNothing);
      expect(find.byType(IntakeScreen), findsOneWidget);
      expect(find.byType(PlaceholderContentBanner), findsNothing);
    });

    testWidgets('debug build: the banner stays on the programme', (
      tester,
    ) async {
      await pumpApp(
        tester,
        assets: placeholderVariants['rule table'],
        allowPlaceholder: true,
      );
      await tapKey(tester, 'region_shoulders');
      await tapText(tester, 'Continue');
      await answerRedFlagsNo(tester);
      await tapKey(tester, 'time_long');
      await tapKey(tester, 'shoulders_more_no');
      await tapText(tester, 'View my programme');
      expect(find.byType(ProgrammeScreen), findsOneWidget);
      expect(find.byType(PlaceholderContentBanner), findsOneWidget);
    });

    testWidgets('reviewed content shows no banner in a debug build', (
      tester,
    ) async {
      await pumpApp(tester, allowPlaceholder: true);
      expect(find.byType(IntakeScreen), findsOneWidget);
      expect(find.byType(PlaceholderContentBanner), findsNothing);
    });

    final failures = <String, Map<String, String?>>{
      'a missing questionnaire': {questionnairePath: null},
      'a malformed questionnaire': {questionnairePath: '{"regions": 3'},
      'a missing rule table': {rulesPath: null},
      'a rule table that does not fit the questionnaire': {
        questionnairePath: jsonEncode(testQuestionnaireJson()),
      },
      'a missing exercise index': {
        questionnairePath: jsonEncode(testQuestionnaireJson()),
        rulesPath: jsonEncode(testRulesJson()),
        'assets/exercises/rule_table.json': null,
      },
      'a malformed exercise file': {
        questionnairePath: jsonEncode(testQuestionnaireJson()),
        rulesPath: jsonEncode(testRulesJson()),
        'assets/exercises/wall_slide.json': '{}',
      },
    };
    for (final MapEntry(key: what, value: overrides) in failures.entries) {
      for (final debug in [false, true]) {
        testWidgets('${debug ? 'debug' : 'release'} build: $what is a hard '
            'stop, never a programme', (tester) async {
          final container = await pumpApp(
            tester,
            assets: testAssetReader(overrides),
            allowPlaceholder: debug,
          );
          expect(find.text("The app can't continue"), findsOneWidget);
          expect(find.byType(IntakeScreen), findsNothing);
          expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
          // The controller has no engine to work with.
          expect(
            () => container
                .read(intakeControllerProvider.notifier)
                .toggleRegion('shoulders'),
            throwsStateError,
          );
          expect(container.read(intakeControllerProvider).result, isNull);
          routerOf(container).go(Routes.programme);
          await tester.pumpAndSettle();
          expect(find.byType(ProgrammeScreen), findsNothing);
        });
      }
    }
  });
}
