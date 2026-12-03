import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/app/router.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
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
  Routes.welcome,
  Routes.underAge,
  Routes.intake,
  Routes.professionalAdvice,
  Routes.programme,
  Routes.sessionFinished,
  Routes.coachPattern,
  '/coach/wall_slide',
  '/coach/split_squat',
  '/coach/no_such_exercise',
  Routes.dev,
];

/// Every registered route, plus concrete coaching paths.
List<String> _pathsToTry(ProviderContainer container) => [
  ...allRoutePaths(container),
  Routes.coach('wall_slide'),
  Routes.coach('split_squat'),
];

/// Every onboarding record that is not complete. Camera privacy (p) is no
/// longer part of onboarding (D28): it is shown before the first camera
/// permission request, so it does not decide completeness.
final _incompleteRecords = [
  for (final d in [false, true])
    for (final a in [false, true])
      for (final p in [false, true])
        if (!(d && a))
          OnboardingRecord(
            disclaimerAccepted: d,
            adultConfirmed: a,
            privacyAcknowledged: p,
          ),
];

/// Runs a real intake through the rule engine on the test content. With
/// [redFlag], the check-first question is answered "yes".
Future<IntakeState> _intake({required bool redFlag}) async {
  final container = ProviderContainer(
    overrides: [
      assetReaderProvider.overrideWithValue(reviewedContent()),
      allowPlaceholderContentProvider.overrideWithValue(false),
      userDataStoreProvider.overrideWithValue(InMemoryUserDataStore()),
    ],
  );
  addTearDown(container.dispose);
  await container.read(contentGateProvider.future);
  final controller = container.read(intakeControllerProvider.notifier)
    ..toggleRegion('shoulders')
    ..submitRegions()
    ..answerRedFlag('rf1', yes: false)
    ..answerRedFlag('rf2', yes: redFlag);
  if (!redFlag) {
    controller.answerRedFlag('rf3', yes: false);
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

    test('nothing past the welcome page until it is accepted (ON-1, '
        'ON-2)', () {
      for (final record in _incompleteRecords) {
        for (final location in _everyLocation) {
          expect(
            redirectFor(
                  location: location,
                  onboarding: OnboardingState(record: record),
                  intake: IntakeState(),
                ) ??
                location,
            Routes.welcome,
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

    test('the programme and the session summary need a generated '
        'programme', () async {
      for (final location in [Routes.programme, Routes.sessionFinished]) {
        expect(
          redirectFor(
            location: location,
            onboarding: done,
            intake: IntakeState(),
          ),
          Routes.intake,
          reason: location,
        );
      }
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

    test(
      'coaching opens only for an exercise in the generated programme',
      () async {
        for (final id in ['wall_slide', 'split_squat']) {
          expect(
            redirectFor(
              location: Routes.coach(id),
              onboarding: done,
              intake: IntakeState(),
            ),
            Routes.intake,
            reason: id,
          );
        }
        // A shoulders-only programme: wall slide.
        final intake = await _intake(redFlag: false);
        expect(intake.programme!.exercises.map((e) => e.exerciseId), [
          'wall_slide',
        ]);
        expect(
          redirectFor(
            location: Routes.coach('wall_slide'),
            onboarding: done,
            intake: intake,
          ),
          isNull,
        );
        for (final location in [
          Routes.coach('split_squat'),
          Routes.coach('no_such_exercise'),
          Routes.coachPattern,
        ]) {
          expect(
            redirectFor(location: location, onboarding: done, intake: intake),
            Routes.programme,
            reason: location,
          );
        }
      },
    );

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
    testWidgets('first launch opens the welcome page, and no route gets past '
        'it (ON-1)', (tester) async {
      final container = await pumpApp(
        tester,
        onboarding: const OnboardingRecord(),
        devTools: true,
      );
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(allRoutePaths(container), contains(Routes.coachPattern));
      for (final path in _pathsToTry(container)) {
        for (final navigate in [
          routerOf(container).go,
          routerOf(container).push,
          routerOf(container).replace,
        ]) {
          navigate(path);
          await tester.pumpAndSettle();
          expect(locationOf(container), Routes.welcome, reason: path);
          expect(find.byType(WelcomeScreen), findsOneWidget);
          expect(find.byType(CoachingScreen), findsNothing);
        }
      }
    });

    testWidgets('the posture check is gone: no route, no programme '
        'button, no developer entry (D39, D43)', (tester) async {
      final container = await pumpApp(tester, devTools: true);
      await tapKey(tester, 'region_shoulders');
      await tapText(tester, 'Continue');
      await answerRedFlagsNo(tester);
      await tapKey(tester, 'time_long');
      await tapKey(tester, 'shoulders_more_no');
      await tapText(tester, 'View my programme');
      expect(find.byType(ProgrammeScreen), findsOneWidget);

      expect(
        allRoutePaths(container).where((p) => p.contains('posture')),
        isEmpty,
      );
      expect(find.byKey(const ValueKey('open_posture_check')), findsNothing);
      expect(find.textContaining('Posture check'), findsNothing);

      // The old path opens no posture screen.
      routerOf(container).go('/posture-check');
      await tester.pumpAndSettle();
      expect(find.textContaining('Posture check'), findsNothing);

      // Developer tools still open, without the posture spike.
      routerOf(container).go(Routes.dev);
      await tester.pumpAndSettle();
      expect(find.text('Pose spike'), findsOneWidget);
      expect(find.textContaining('Posture check'), findsNothing);
    });

    for (final (index, MapEntry(key: id, value: level))
        in testRedFlagLevels.entries.indexed) {
      testWidgets('after a $level red-flag yes no route leads to a programme '
          '(NF-7, D27)', (tester) async {
        final container = await pumpApp(tester, devTools: true);
        await tapKey(tester, 'region_shoulders');
        await tapText(tester, 'Continue');
        for (final earlier in testRedFlagLevels.keys.take(index)) {
          await tapKey(tester, '${earlier}_no');
        }
        await tapKey(tester, '${id}_yes');

        expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
        expect(find.byKey(ValueKey('advice_$level')), findsOneWidget);
        expect(allRoutePaths(container), contains(Routes.programme));
        expect(allRoutePaths(container), contains(Routes.coachPattern));
        for (final path in _pathsToTry(container)) {
          for (final navigate in [
            routerOf(container).go,
            routerOf(container).push,
            routerOf(container).replace,
          ]) {
            navigate(path);
            await tester.pumpAndSettle();
            expect(locationOf(container), Routes.professionalAdvice);
            expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
            expect(find.byKey(ValueKey('advice_$level')), findsOneWidget);
            expect(find.byType(ProgrammeScreen), findsNothing);
            expect(find.byType(IntakeScreen), findsNothing);
            expect(find.byType(CoachingScreen), findsNothing);
          }
        }

        // The system back button does not leave the screen either.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);

        // And the intake can no longer be changed into a programme.
        final controller = container.read(intakeControllerProvider.notifier)
          ..back();
        for (final rf in testRedFlagLevels.keys) {
          controller.answerRedFlag(rf, yes: false);
        }
        controller
          ..answer('time', 'long')
          ..answer('shoulders_more', 'no')
          ..submit();
        await tester.pumpAndSettle();
        expect(container.read(intakeControllerProvider).programme, isNull);
        expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
      });

      testWidgets('the $level advice screen has nothing to tap', (
        tester,
      ) async {
        await pumpApp(tester);
        await tapKey(tester, 'region_hips');
        await tapText(tester, 'Continue');
        for (final earlier in testRedFlagLevels.keys.take(index)) {
          await tapKey(tester, '${earlier}_no');
        }
        await tapKey(tester, '${id}_yes');
        expect(find.byKey(ValueKey('advice_$level')), findsOneWidget);
        expect(find.bySubtype<ButtonStyleButton>(), findsNothing);
        expect(find.bySubtype<IconButton>(), findsNothing);
        expect(find.bySubtype<InkResponse>(), findsNothing);
      });
    }

    testWidgets('the programme route is closed until a programme exists', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      routerOf(container).go(Routes.programme);
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.intake);
      expect(find.byType(ProgrammeScreen), findsNothing);
    });

    testWidgets('the coaching route is closed until a programme exists', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      for (final navigate in [
        routerOf(container).go,
        routerOf(container).push,
        routerOf(container).replace,
      ]) {
        navigate(Routes.coach('wall_slide'));
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.intake);
        expect(find.byType(CoachingScreen), findsNothing);
      }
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
