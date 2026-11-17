import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/coaching/coaching_screen.dart';
import '../features/intake/intake_controller.dart';
import '../features/intake/intake_screen.dart';
import '../features/intake/professional_advice_screen.dart';
import '../features/intake/programme_content.dart';
import '../features/onboarding/onboarding_controller.dart';
import '../features/onboarding/onboarding_screens.dart';
import '../features/programme/programme_run.dart';
import '../features/programme/programme_screen.dart';
import 'dev_tools.dart';
import 'routes.dart';

/// Where [location] must go instead, or null to allow it. Every navigation
/// passes through here, so these are the app's safety gates:
///
/// - ON-1, ON-2: until onboarding is complete, only the next onboarding
///   step is reachable. After "under 18", only the explanation.
/// - NF-7: after a red-flag "yes", only the professional-advice screen.
/// - The programme screen needs a programme the rule engine generated.
/// - Coaching opens only for an exercise in that programme.
///
/// The developer screens get no exemption.
String? redirectFor({
  required String location,
  required OnboardingState onboarding,
  required IntakeState intake,
}) {
  String? only(String route) => location == route ? null : route;

  final record = onboarding.record;
  if (onboarding.underAge) return only(Routes.underAge);
  if (!record.disclaimerAccepted) return only(Routes.disclaimer);
  if (!record.adultConfirmed) return only(Routes.age);
  if (!record.privacyAcknowledged) return only(Routes.privacy);

  if (intake.advisedToSeeProfessional) return only(Routes.professionalAdvice);

  final hasProgramme = intake.programme != null;
  if (location.startsWith(Routes.onboardingPrefix) ||
      location == Routes.professionalAdvice ||
      location == '/') {
    return hasProgramme ? Routes.programme : Routes.intake;
  }
  if (location == Routes.programme && !hasProgramme) return Routes.intake;
  if (location == Routes.intake && hasProgramme) return Routes.programme;
  if (location.startsWith(Routes.coachPrefix)) {
    final programme = intake.programme;
    if (programme == null) return Routes.intake;
    final id = location.substring(Routes.coachPrefix.length);
    final inProgramme = programme.exercises.any((e) => e.exerciseId == id);
    return inProgramme ? null : Routes.programme;
  }
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run the redirect whenever onboarding or the intake changes.
  final refresh = ValueNotifier(0);
  ref
    ..listen(onboardingControllerProvider, (_, _) => refresh.value++)
    ..listen(intakeControllerProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: Routes.intake,
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(
      location: state.matchedLocation,
      onboarding: ref.read(onboardingControllerProvider),
      intake: ref.read(intakeControllerProvider),
    ),
    routes: [
      GoRoute(
        path: Routes.disclaimer,
        builder: (_, _) => const DisclaimerScreen(),
      ),
      GoRoute(path: Routes.age, builder: (_, _) => const AgeScreen()),
      GoRoute(path: Routes.underAge, builder: (_, _) => const UnderAgeScreen()),
      GoRoute(
        path: Routes.privacy,
        builder: (_, _) => const CameraPrivacyScreen(),
      ),
      GoRoute(path: Routes.intake, builder: (_, _) => const IntakeGateScreen()),
      GoRoute(
        path: Routes.professionalAdvice,
        builder: (_, _) => const ProfessionalAdviceScreen(),
      ),
      GoRoute(
        path: Routes.programme,
        builder: (_, _) => const _ProgrammeRoute(),
      ),
      GoRoute(
        path: Routes.coachPattern,
        builder: (_, state) =>
            _CoachingRoute(exerciseId: state.pathParameters['exerciseId']!),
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

class _ProgrammeRoute extends ConsumerWidget {
  const _ProgrammeRoute();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final programme = ref.watch(intakeControllerProvider).programme;
    // The redirect only lets this route open with a programme.
    if (programme == null) return const SizedBox.shrink();
    final gate = ref.watch(contentGateProvider).value;
    return ProgrammeScreen(
      programme: programme,
      showPlaceholderBanner: gate is ContentReady && gate.showPlaceholderBanner,
      completed: ref.watch(programmeRunProvider),
      // The coaching screen asks for camera access when it first needs the
      // camera (ON-4).
      onStartExercise: (context, exercise) =>
          context.push(Routes.coach(exercise.exerciseId)),
    );
  }
}

/// Coaches one programme exercise with its prescribed reps or hold time,
/// then marks it done and returns to the programme. The side facing the
/// camera comes from the exercise data (D15).
class _CoachingRoute extends ConsumerWidget {
  const _CoachingRoute({required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref
        .watch(intakeControllerProvider)
        .programme
        ?.exercises
        .where((e) => e.exerciseId == exerciseId)
        .firstOrNull;
    // The redirect only lets this route open for a programme exercise.
    if (exercise == null) return const SizedBox.shrink();
    return CoachingScreen(
      exerciseId: exercise.exerciseId,
      targetReps: exercise.reps,
      targetHoldSeconds: exercise.holdSeconds,
      onFinished: (summary) {
        ref.read(programmeRunProvider.notifier).record(summary);
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Routes.programme);
        }
      },
    );
  }
}
