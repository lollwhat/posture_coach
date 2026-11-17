import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/router.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/intake/intake_controller.dart';
import 'package:posture_coach/features/intake/intake_screen.dart';
import 'package:posture_coach/features/intake/professional_advice_screen.dart';
import 'package:posture_coach/features/intake/programme_content.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/onboarding_screens.dart';
import 'package:posture_coach/features/programme/programme_screen.dart';

import '../support/test_content.dart';

const _everyLocation = [
  '/',
  Routes.disclaimer,
  Routes.age,
  Routes.underAge,
  Routes.privacy,
  Routes.intake,
  Routes.professionalAdvice,
  Routes.programme,
  Routes.dev,
];

/// Every onboarding record that is not complete.
final _incompleteRecords = [
  for (final d in [false, true])
    for (final a in [false, true])
      for (final p in [false, true])
        if (!(d && a && p))
          OnboardingRecord(
            disclaimerAccepted: d,
            adultConfirmed: a,
            privacyAcknowledged: p,
          ),
];

/// Runs a real intake through the rule engine on the test content.
Future<IntakeState> _intake({required bool redFlag}) async {
  final container = ProviderContainer(
    overrides: [
      assetReaderProvider.overrideWithValue(reviewedContent()),
      allowPlaceholderContentProvider.overrideWithValue(false),
    ],
  );
  addTearDown(container.dispose);
  await container.read(contentGateProvider.future);
  final controller = container.read(intakeControllerProvider.notifier)
    ..toggleRegion('shoulders')
    ..submitRegions()
    ..answerRedFlag('rf1', yes: false)
    ..answerRedFlag('rf2', yes: redFlag)
    ..submit();
  if (!redFlag) {
    controller
      ..answer('time', 'long')
      ..answer('shoulders_more', 'no')
      ..submit();
  }
  return container.read(intakeControllerProvider);
}

void main() {
  const done = OnboardingState(record: completedOnboarding);

  group('redirectFor', () {
    test('before onboarding is complete, no location outside onboarding is '
        'allowed (ON-1)', () {
      for (final record in _incompleteRecords) {
        for (final location in _everyLocation) {
          final target =
              redirectFor(
                location: location,
                onboarding: OnboardingState(record: record),
                intake: IntakeState(),
              ) ??
              location;
          expect(
            target,
            startsWith(Routes.onboardingPrefix),
            reason: '$location with $record',
          );
          expect(target, isNot(Routes.underAge));
        }
      }
    });

    test('nothing past the disclaimer until it is accepted (ON-1)', () {
      for (final record in _incompleteRecords.where(
        (r) => !r.disclaimerAccepted,
      )) {
        for (final location in _everyLocation) {
          expect(
            redirectFor(
                  location: location,
                  onboarding: OnboardingState(record: record),
                  intake: IntakeState(),
                ) ??
                location,
            Routes.disclaimer,
          );
        }
      }
    });

    test('after "under 18" only the explanation is reachable, whatever was '
        'stored (ON-2)', () {
      for (final record in [..._incompleteRecords, completedOnboarding]) {
        for (final location in _everyLocation) {
          expect(
            redirectFor(
                  location: location,
                  onboarding: OnboardingState(record: record, underAge: true),
                  intake: IntakeState(),
                ) ??
                location,
            Routes.underAge,
          );
        }
      }
    });

    test('after a red-flag yes every location leads to professional advice '
        '(NF-7)', () async {
      final intake = await _intake(redFlag: true);
      expect(intake.result, isA<ProfessionalAdvice>());
      expect(intake.programme, isNull);
      for (final location in _everyLocation) {
        expect(
          redirectFor(location: location, onboarding: done, intake: intake) ??
              location,
          Routes.professionalAdvice,
          reason: location,
        );
      }
    });

    test('the programme needs a generated programme', () async {
      expect(
        redirectFor(
          location: Routes.programme,
          onboarding: done,
          intake: IntakeState(),
        ),
        Routes.intake,
      );
      final intake = await _intake(redFlag: false);
      expect(intake.programme, isNotNull);
      expect(
        redirectFor(
          location: Routes.programme,
          onboarding: done,
          intake: intake,
        ),
        isNull,
      );
      expect(
        redirectFor(
          location: Routes.professionalAdvice,
          onboarding: done,
          intake: intake,
        ),
        Routes.programme,
      );
    });

    test('professional advice is not reachable without a red flag', () {
      expect(
        redirectFor(
          location: Routes.professionalAdvice,
          onboarding: done,
          intake: IntakeState(),
        ),
        Routes.intake,
      );
    });
  });

  group('router', () {
    testWidgets('first launch opens the disclaimer, and no route gets past '
        'it (ON-1)', (tester) async {
      final container = await pumpApp(
        tester,
        onboarding: const OnboardingRecord(),
        devTools: true,
      );
      expect(find.byType(DisclaimerScreen), findsOneWidget);
      for (final path in allRoutePaths(container)) {
        routerOf(container).go(path);
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.disclaimer, reason: path);
        expect(find.byType(DisclaimerScreen), findsOneWidget);
        routerOf(container).push(path);
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.disclaimer, reason: path);
      }
    });

    testWidgets('after a red-flag yes no route leads to a programme (NF-7)', (
      tester,
    ) async {
      final container = await pumpApp(tester, devTools: true);
      await tapKey(tester, 'region_shoulders');
      await tapText(tester, 'Continue');
      await tapKey(tester, 'rf1_yes');
      await tapKey(tester, 'rf2_no');
      await tapText(tester, 'Continue');

      expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
      expect(allRoutePaths(container), contains(Routes.programme));
      for (final path in allRoutePaths(container)) {
        for (final navigate in [
          routerOf(container).go,
          routerOf(container).push,
          routerOf(container).replace,
        ]) {
          navigate(path);
          await tester.pumpAndSettle();
          expect(locationOf(container), Routes.professionalAdvice);
          expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
          expect(find.byType(ProgrammeScreen), findsNothing);
          expect(find.byType(IntakeScreen), findsNothing);
        }
      }

      // The system back button does not leave the screen either.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);

      // And the intake can no longer be changed into a programme.
      container.read(intakeControllerProvider.notifier)
        ..answerRedFlag('rf1', yes: false)
        ..answer('time', 'long')
        ..answer('shoulders_more', 'no')
        ..submit();
      await tester.pumpAndSettle();
      expect(container.read(intakeControllerProvider).programme, isNull);
      expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
    });

    testWidgets('the professional-advice screen has nothing to tap', (
      tester,
    ) async {
      await pumpApp(tester);
      await tapKey(tester, 'region_hips');
      await tapText(tester, 'Continue');
      await tapKey(tester, 'rf1_no');
      await tapKey(tester, 'rf2_yes');
      await tapText(tester, 'Continue');
      expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
      expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
      expect(find.bySubtype<IconButton>(), findsNothing);
      expect(find.bySubtype<InkResponse>(), findsNothing);
    });

    testWidgets('the programme route is closed until a programme exists', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      routerOf(container).go(Routes.programme);
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.intake);
      expect(find.byType(ProgrammeScreen), findsNothing);
    });

    testWidgets('placeholder content keeps the programme route closed in a '
        'release build (D19)', (tester) async {
      final container = await pumpApp(
        tester,
        assets: testAssetReader({
          questionnairePath: jsonEncode(
            testQuestionnaireJson(status: 'placeholder'),
          ),
          rulesPath: jsonEncode(testRulesJson()),
        }),
      );
      routerOf(container).go(Routes.programme);
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.intake);
      expect(find.text('Content not ready'), findsOneWidget);
    });
  });
}
