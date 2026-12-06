import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/about/about_screen.dart';
import '../features/coaching/coaching_run_screen.dart';
import '../features/exercise/exercise_screen.dart';
import '../features/history/history_screen.dart';
import '../features/home/home_content.dart';
import '../features/home/home_screen.dart';
import '../features/onboarding/onboarding_controller.dart';
import '../features/onboarding/onboarding_screens.dart';
import 'dev_tools.dart';
import 'routes.dart';

/// Where [location] (a path) must go instead, or null to allow it. Every
/// navigation passes through here, so these are the app's safety gates:
///
/// - ON-1: until the disclaimer is accepted, only it is reachable. After
///   that, onboarding routes go home.
/// - The exercise and coaching routes open only for an exercise on a home
///   card that has coaching data (D16), and only once [content] is loaded
///   and allowed by the content gate (D19).
/// - Anything else unknown goes home.
///
/// The developer screens get no exemption.
String? redirectFor({
  required String location,
  required OnboardingState onboarding,
  required HomeContentGate? content,
}) {
  if (!onboarding.isComplete) {
    return location == Routes.disclaimer ? null : Routes.disclaimer;
  }
  if (location.startsWith(Routes.onboardingPrefix)) return Routes.home;

  for (final prefix in [Routes.exercisePrefix, Routes.coachPrefix]) {
    if (location.startsWith(prefix)) {
      final id = location.substring(prefix.length);
      return homeExercise(content, id) == null ? Routes.home : null;
    }
  }
  const known = {Routes.home, Routes.history, Routes.about, Routes.dev};
  return known.contains(location) ? null : Routes.home;
}

/// The content gate and [exerciseId]'s catalogue entry and coaching data,
/// if [content] may run and [exerciseId] is on a home card with coaching
/// data (D16); otherwise null.
({
  HomeContentReady gate,
  CatalogueExercise catalogue,
  ExerciseDefinition exercise,
})?
homeExercise(HomeContentGate? content, String exerciseId) {
  if (content is! HomeContentReady) return null;
  final c = content.content;
  final onCard = c.home.bodyParts.any(
    (p) => p.exerciseIds.contains(exerciseId),
  );
  final catalogue = c.catalogue.exercises[exerciseId];
  final exercise = c.exercises.exercises[exerciseId];
  if (!onCard || catalogue == null || exercise == null) return null;
  return (gate: content, catalogue: catalogue, exercise: exercise);
}

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run the redirect whenever onboarding or the content gate changes.
  // Only the onboarding field the redirect reads: storing the
  // camera-privacy note during coaching (D28) must not refresh the router,
  // which would drop the pending push of the coaching route, so Start would
  // stop working.
  final refresh = ValueNotifier(0);
  ref
    ..listen(
      onboardingControllerProvider.select((s) => s.isComplete),
      (_, _) => refresh.value++,
    )
    ..listen(homeContentGateProvider, (_, _) => refresh.value++);

  HomeContentGate? content() => ref.read(homeContentGateProvider).value;

  final router = GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(
      location: state.uri.path,
      onboarding: ref.read(onboardingControllerProvider),
      content: content(),
    ),
    // A path no route matches (the redirect lets none through, except
    // `/dev` in a build without developer tools): go home.
    onException: (_, _, router) => router.go(Routes.home),
    routes: [
      GoRoute(
        path: Routes.disclaimer,
        pageBuilder: (_, state) =>
            _onboardingPage(state, const DisclaimerScreen()),
      ),
      GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
      GoRoute(
        path: Routes.exercisePattern,
        builder: (_, state) {
          final found = homeExercise(
            content(),
            state.pathParameters['exerciseId']!,
          );
          // The redirect only lets this route open for a home exercise; the
          // gate does not change once loaded, so this is only a fallback.
          if (found == null) return const SizedBox.shrink();
          return ExerciseScreen(
            catalogue: found.catalogue,
            exercise: found.exercise,
            showPlaceholderBanner: found.gate.showPlaceholderBanner,
          );
        },
      ),
      GoRoute(path: Routes.history, builder: (_, _) => const HistoryScreen()),
      GoRoute(path: Routes.about, builder: (_, _) => const AboutScreen()),
      GoRoute(
        path: Routes.coachPattern,
        builder: (_, state) {
          final id = state.pathParameters['exerciseId']!;
          final found = homeExercise(content(), id);
          // The redirect only lets this route open for a home exercise.
          if (found == null) return const SizedBox.shrink();
          return _CoachingRoute(
            catalogue: found.catalogue,
            restSeconds:
                found.gate.content.catalogue.timing.restSecondsBetweenSets,
          );
        },
      ),
      if (ref.watch(devToolsEnabledProvider))
        GoRoute(path: Routes.dev, builder: (_, _) => const DevHomeScreen()),
    ],
  );
  ref
    ..onDispose(router.dispose)
    ..onDispose(refresh.dispose);
  return router;
});

/// Onboarding pages fade in over [onboardingTransition]. Without this, go_router
/// gave these pages no transition here (checked in widget tests), so the page
/// change was instant. The onboarding pages wait for this transition to finish
/// before taking taps (see onboarding_screens).
Page<void> _onboardingPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: onboardingTransition,
      transitionsBuilder: (_, animation, _, page) =>
          FadeTransition(opacity: animation, child: page),
    );

/// Coaches a run of an exercise (M9): its sets at the catalogue reps or
/// hold time and `perSide` (D29), the number of sets from its set level
/// (D30), with a rest between sets, saved to History as one entry. After
/// the final summary it returns to the exercise screen (developer's
/// decision, 6 Dec), which then shows any set offer the run earned. The
/// side facing the camera comes from the exercise data (D15).
class _CoachingRoute extends StatelessWidget {
  const _CoachingRoute({required this.catalogue, required this.restSeconds});

  final CatalogueExercise catalogue;
  final int restSeconds;

  @override
  Widget build(BuildContext context) {
    final id = catalogue.id;
    return CoachingRunScreen(
      catalogue: catalogue,
      restSeconds: restSeconds,
      onLeave: ({required saved}) {
        if (!saved) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(
              content: Text("Part of this run couldn't be saved to History."),
            ),
          );
        }
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Routes.exercise(id));
        }
      },
    );
  }
}
