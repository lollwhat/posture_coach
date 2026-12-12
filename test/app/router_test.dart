import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/router.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/exercise/exercise_screen.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/home/home_screen.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/onboarding_screens.dart';

import '../support/test_content.dart';

/// Paths of the old flow, removed in M8 (D40, D41, D43(d)), and of the
/// posture check (D39, D43).
const _removedPaths = [
  '/onboarding/welcome',
  '/onboarding/under-age',
  '/intake',
  '/professional-advice',
  '/programme',
  '/session-finished',
  '/posture-check',
];

const _locations = [
  Routes.home,
  Routes.disclaimer,
  Routes.history,
  Routes.about,
  Routes.dev,
  Routes.exercisePattern,
  '/exercise/wall_slide',
  '/exercise/split_squat',
  '/exercise/no_such_exercise',
  Routes.coachPattern,
  '/coach/wall_slide',
  '/coach/split_squat',
  '/coach/no_such_exercise',
  '/no/such/page',
  ..._removedPaths,
];

/// Every registered route, plus concrete exercise and coaching paths.
List<String> _pathsToTry(ProviderContainer container) => [
  ...allRoutePaths(container),
  for (final id in ['wall_slide', 'split_squat']) ...[
    Routes.exercise(id),
    Routes.coach(id),
  ],
];

/// The camera-privacy note is not part of onboarding (D28), so it does not
/// decide completeness.
const _incompleteRecords = [
  OnboardingRecord(),
  OnboardingRecord(privacyAcknowledged: true),
];

void main() {
  const done = OnboardingState(record: completedOnboarding);

  late HomeContent shipped;
  setUpAll(() async => shipped = await loadHomeContent(testAssetReader()));

  group('redirectFor', () {
    test('until the disclaimer is accepted only it is reachable (ON-1)', () {
      for (final record in _incompleteRecords) {
        for (final location in _locations) {
          for (final content in [null, HomeContentReady(shipped)]) {
            expect(
              redirectFor(
                location: location,
                onboarding: OnboardingState(record: record),
                content: content,
              ),
              location == Routes.disclaimer ? isNull : Routes.disclaimer,
              reason: '$location, $record',
            );
          }
        }
      }
    });

    test('after acceptance, until the intro is finished or skipped, only '
        'the intro is reachable (D62)', () {
      const intro = OnboardingState(
        record: OnboardingRecord(disclaimerAccepted: true, introDue: true),
      );
      for (final location in [..._locations, Routes.intro]) {
        for (final content in [null, HomeContentReady(shipped)]) {
          expect(
            redirectFor(
              location: location,
              onboarding: intro,
              content: content,
            ),
            location == Routes.intro ? isNull : Routes.intro,
            reason: location,
          );
        }
      }
      // A due intro never comes before the disclaimer.
      expect(
        redirectFor(
          location: Routes.intro,
          onboarding: const OnboardingState(
            record: OnboardingRecord(introDue: true),
          ),
          content: null,
        ),
        Routes.disclaimer,
      );
    });

    test('after acceptance the disclaimer and other onboarding paths go '
        'home', () {
      for (final location in [
        Routes.intro,
        Routes.disclaimer,
        '/onboarding/welcome',
        Routes.onboardingPrefix,
      ]) {
        expect(
          redirectFor(location: location, onboarding: done, content: null),
          Routes.home,
          reason: location,
        );
      }
    });

    test('home, history, about and the developer screens open after '
        'acceptance; developer screens get no exemption before', () {
      for (final location in [
        Routes.home,
        Routes.history,
        Routes.about,
        Routes.dev,
      ]) {
        expect(
          redirectFor(location: location, onboarding: done, content: null),
          isNull,
          reason: location,
        );
      }
      expect(
        redirectFor(
          location: Routes.dev,
          onboarding: const OnboardingState(record: OnboardingRecord()),
          content: null,
        ),
        Routes.disclaimer,
      );
    });

    test('the exercise and coaching routes open for each home exercise '
        'with coaching data (D16)', () {
      final ready = HomeContentReady(shipped);
      for (final id in ['wall_slide', 'split_squat']) {
        for (final location in [Routes.exercise(id), Routes.coach(id)]) {
          expect(
            redirectFor(location: location, onboarding: done, content: ready),
            isNull,
            reason: location,
          );
        }
      }
    });

    test('an unknown exercise id, an empty one or a longer path goes '
        'home', () {
      final ready = HomeContentReady(shipped);
      for (final prefix in [Routes.exercisePrefix, Routes.coachPrefix]) {
        for (final rest in [
          'no_such_exercise',
          '',
          'wall_slide/more',
          'WALL_SLIDE',
        ]) {
          expect(
            redirectFor(
              location: '$prefix$rest',
              onboarding: done,
              content: ready,
            ),
            Routes.home,
            reason: '$prefix$rest',
          );
        }
      }
    });

    test('the routine builder (R4) opens for a new routine, a positive '
        'routine id or a preset id, once the content gate allows it', () {
      final ready = HomeContentReady(shipped);
      for (final location in [
        Routes.newRoutine,
        Routes.routine(1),
        Routes.routine(42),
        Routes.preset('upper_body'),
        // Unknown ids open the builder route, which goes home itself.
        Routes.preset('no_such_preset'),
      ]) {
        expect(
          redirectFor(location: location, onboarding: done, content: ready),
          isNull,
          reason: location,
        );
        for (final gate in [null, const HomeContentNotReady()]) {
          expect(
            redirectFor(location: location, onboarding: done, content: gate),
            Routes.home,
            reason: '$location with $gate',
          );
        }
      }
      for (final location in [
        '/routines/0',
        '/routines/-3',
        '/routines/abc',
        '/routines/',
        '/routines/1/more',
        '/presets/',
        '/presets/a/b',
      ]) {
        expect(
          redirectFor(location: location, onboarding: done, content: ready),
          Routes.home,
          reason: location,
        );
      }
    });

    test('an exercise in the catalogue with coaching data but on no home '
        'card does not open', () {
      final onlyShoulders = HomeContent(
        home: HomeCatalogue(
          version: 'test',
          status: ContentStatus.provisional,
          source: 'test',
          bodyParts: [
            BodyPart(
              id: 'shoulders_upper_back',
              label: 'Shoulders and upper back',
              exerciseIds: ['wall_slide'],
            ),
          ],
        ),
        catalogue: shipped.catalogue,
        exercises: shipped.exercises,
      );
      expect(shipped.catalogue.exercises, contains('split_squat'));
      expect(shipped.exercises.exercises, contains('split_squat'));
      for (final location in [
        Routes.exercise('split_squat'),
        Routes.coach('split_squat'),
      ]) {
        expect(
          redirectFor(
            location: location,
            onboarding: done,
            content: HomeContentReady(onlyShoulders),
          ),
          Routes.home,
          reason: location,
        );
      }
    });

    test('the exercise and coaching routes stay closed while the content '
        'is loading, not ready (D19) or failed to load', () {
      for (final content in <HomeContentGate?>[
        null,
        const HomeContentNotReady(),
        const HomeContentLoadFailed('test'),
      ]) {
        for (final location in [
          Routes.exercise('wall_slide'),
          Routes.coach('wall_slide'),
        ]) {
          expect(
            redirectFor(location: location, onboarding: done, content: content),
            Routes.home,
            reason: '$location, $content',
          );
        }
      }
    });

    test('removed and unknown paths go home', () {
      for (final location in [..._removedPaths, '/no/such/page', '']) {
        if (location.startsWith(Routes.onboardingPrefix)) continue;
        expect(
          redirectFor(
            location: location,
            onboarding: done,
            content: HomeContentReady(shipped),
          ),
          Routes.home,
          reason: location,
        );
      }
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
      expect(allRoutePaths(container), contains(Routes.coachPattern));
      for (final path in [..._pathsToTry(container), ..._removedPaths]) {
        for (final navigate in [
          routerOf(container).go,
          routerOf(container).push,
          routerOf(container).replace,
        ]) {
          navigate(path);
          await tester.pumpAndSettle();
          expect(locationOf(container), Routes.disclaimer, reason: path);
          expect(find.byType(DisclaimerScreen), findsOneWidget);
          expect(find.byType(CoachingScreen), findsNothing);
          expect(find.byType(ExerciseScreen), findsNothing);
        }
      }
    });

    testWidgets('the routes are disclaimer, home, exercises, pick exercise, '
        'exercise, coaching, routine run, Ready (R7), the routine builder '
        '(new, routine, preset; R4), history, about, dev and the first-run '
        'intro (D62)', (tester) async {
      final container = await pumpApp(tester, devTools: true);
      expect(allRoutePaths(container), hasLength(15));
      expect(allRoutePaths(container).toSet(), {
        Routes.disclaimer,
        Routes.intro,
        Routes.home,
        Routes.exercises,
        Routes.pickExercise,
        Routes.exercisePattern,
        Routes.coachPattern,
        Routes.run,
        Routes.ready,
        Routes.newRoutine,
        Routes.routinePattern,
        Routes.presetPattern,
        Routes.history,
        Routes.about,
        Routes.dev,
      });
    });

    testWidgets('the old flow is gone: its paths open home (D40, D41, '
        'D43(d))', (tester) async {
      final container = await pumpApp(tester, devTools: true);
      for (final path in _removedPaths) {
        routerOf(container).go(path);
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.home, reason: path);
        expect(find.byType(HomeScreen), findsOneWidget, reason: path);
      }
    });

    testWidgets('the posture check is gone: no route, no home entry, no '
        'developer entry (D39, D43)', (tester) async {
      final container = await pumpApp(tester, devTools: true);
      expect(find.byType(HomeScreen), findsOneWidget);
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

    testWidgets('an unknown exercise id opens neither the exercise screen '
        'nor coaching', (tester) async {
      final container = await pumpApp(tester);
      for (final path in [
        Routes.exercise('no_such_exercise'),
        Routes.coach('no_such_exercise'),
      ]) {
        routerOf(container).go(path);
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.home, reason: path);
        expect(find.byType(ExerciseScreen), findsNothing);
        expect(find.byType(CoachingScreen), findsNothing);
      }
    });

    testWidgets('each home exercise opens its exercise screen and its '
        'coaching route', (tester) async {
      final container = await pumpApp(tester);
      for (final id in ['wall_slide', 'split_squat']) {
        routerOf(container).go(Routes.exercise(id));
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.exercise(id));
        expect(find.byType(ExerciseScreen), findsOneWidget);
        routerOf(container).go(Routes.coach(id));
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.coach(id));
        expect(find.byType(CoachingScreen), findsOneWidget);
      }
    });

    testWidgets('placeholder content keeps the exercise and coaching routes '
        'closed in a release build (D19)', (tester) async {
      final container = await pumpApp(tester, assets: placeholderHomeContent());
      for (final path in [
        Routes.exercise('wall_slide'),
        Routes.coach('wall_slide'),
      ]) {
        routerOf(container).go(path);
        await tester.pumpAndSettle();
        expect(locationOf(container), Routes.home, reason: path);
        expect(find.text('Content not ready'), findsOneWidget);
        expect(find.byType(CoachingScreen), findsNothing);
      }
    });

    testWidgets('a debug build opens placeholder content, with the banner '
        'on home and the exercise screen (D19)', (tester) async {
      final container = await pumpApp(
        tester,
        assets: placeholderHomeContent(),
        allowPlaceholder: true,
      );
      expect(find.textContaining('PLACEHOLDER CONTENT'), findsOneWidget);
      routerOf(container).go(Routes.exercise('wall_slide'));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseScreen), findsOneWidget);
      expect(find.textContaining('PLACEHOLDER CONTENT'), findsOneWidget);
    });
  });
}
