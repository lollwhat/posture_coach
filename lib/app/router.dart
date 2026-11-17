import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/intake/intake_controller.dart';
import '../features/intake/intake_screen.dart';
import '../features/intake/professional_advice_screen.dart';
import '../features/intake/programme_content.dart';
import '../features/onboarding/onboarding_controller.dart';
import '../features/onboarding/onboarding_screens.dart';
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
      onStartExercise: _coachingNotConnected,
    );
  }
}

// TODO(coaching): STUB. Replace with navigation to the live coaching screen
// for `exercise.exerciseId` once that screen is merged (FC-1, PP-1). The
// coaching screen requests camera permission itself (ON-4).
void _coachingNotConnected(BuildContext context, ProgrammeExercise exercise) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Coaching for ${exercise.name} is not connected yet.'),
      ),
    );
}
