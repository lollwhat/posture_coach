import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/about/about_screen.dart';
import '../features/coaching/coaching_screen.dart';
import '../features/history/history_providers.dart';
import '../features/history/history_screen.dart';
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
        pageBuilder: (_, state) =>
            _onboardingPage(state, const DisclaimerScreen()),
      ),
      GoRoute(
        path: Routes.age,
        pageBuilder: (_, state) => _onboardingPage(state, const AgeScreen()),
      ),
      GoRoute(
        path: Routes.underAge,
        pageBuilder: (_, state) =>
            _onboardingPage(state, const UnderAgeScreen()),
      ),
      GoRoute(
        path: Routes.privacy,
        pageBuilder: (_, state) =>
            _onboardingPage(state, const CameraPrivacyScreen()),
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
      GoRoute(path: Routes.history, builder: (_, _) => const HistoryScreen()),
      GoRoute(path: Routes.about, builder: (_, _) => const AboutScreen()),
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

/// Onboarding pages fade in over [onboardingTransition]. Without this, go_router
/// gave these pages no transition here (checked in widget tests), so the page
/// change was instant. The onboarding pages wait for this transition to finish
/// before taking taps (ON-2, see onboarding_screens).
Page<void> _onboardingPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: onboardingTransition,
      transitionsBuilder: (_, animation, _, page) =>
          FadeTransition(opacity: animation, child: page),
    );

class _ProgrammeRoute extends ConsumerStatefulWidget {
  const _ProgrammeRoute();

  @override
  ConsumerState<_ProgrammeRoute> createState() => _ProgrammeRouteState();
}

class _ProgrammeRouteState extends ConsumerState<_ProgrammeRoute> {
  /// A coaching route is open; a second tap on Start (before the first push
  /// has shown) must not open another on top of it.
  bool _coaching = false;

  Future<void> _start(BuildContext context, ProgrammeExercise exercise) async {
    if (_coaching) return;
    _coaching = true;
    try {
      // The coaching screen asks for camera access when it first needs the
      // camera (ON-4).
      await context.push<void>(Routes.coach(exercise.exerciseId));
    } finally {
      _coaching = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final programme = ref.watch(intakeControllerProvider).programme;
    // The redirect only lets this route open with a programme.
    if (programme == null) return const SizedBox.shrink();
    final gate = ref.watch(contentGateProvider).value;
    return ProgrammeScreen(
      programme: programme,
      showPlaceholderBanner: gate is ContentReady && gate.showPlaceholderBanner,
      completed: ref.watch(programmeRunProvider),
      saveFailed:
          ref.watch(currentSessionProvider.select((s) => s.saveFailed)) ||
          ref.watch(storedAtStartProvider.select((s) => s.notSaved)),
      onStartExercise: _start,
      onOpenHistory: () => context.push<void>(Routes.history),
    );
  }
}

/// Coaches one programme exercise with its prescribed reps or hold time,
/// then saves the set to history (HE-1) and returns to the programme. The
/// side facing the camera comes from the exercise data (D15).
class _CoachingRoute extends ConsumerStatefulWidget {
  const _CoachingRoute({required this.exerciseId});

  final String exerciseId;

  @override
  ConsumerState<_CoachingRoute> createState() => _CoachingRouteState();
}

class _CoachingRouteState extends ConsumerState<_CoachingRoute> {
  /// When the screen opened: the set's start time.
  late final DateTime _startedAt;

  @override
  void initState() {
    super.initState();
    _startedAt = ref.read(clockProvider)();
  }

  @override
  Widget build(BuildContext context) {
    final exercise = ref
        .watch(intakeControllerProvider)
        .programme
        ?.exercises
        .where((e) => e.exerciseId == widget.exerciseId)
        .firstOrNull;
    // The redirect only lets this route open for a programme exercise.
    if (exercise == null) return const SizedBox.shrink();
    return CoachingScreen(
      exerciseId: exercise.exerciseId,
      targetReps: exercise.reps,
      targetHoldSeconds: exercise.holdSeconds,
      onFinished: (summary) {
        // Saving finishes in the background; the programme shows the set
        // at once.
        ref
            .read(currentSessionProvider.notifier)
            .record(
              summary,
              exerciseName: exercise.name,
              startedAt: _startedAt,
            );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Routes.programme);
        }
      },
    );
  }
}
