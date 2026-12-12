import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/about/about_screen.dart';
import '../features/exercise/exercise_screen.dart';
import '../features/exercises/exercises_screen.dart';
import '../features/exercises/library.dart';
import '../features/history/history_screen.dart';
import '../features/home/home_content.dart';
import '../features/home/home_screen.dart';
import '../features/onboarding/onboarding_controller.dart';
import '../features/onboarding/onboarding_screens.dart';
import '../features/history/history_providers.dart';
import '../features/home/presets_provider.dart';
import '../features/routines/builder_screen.dart';
import '../features/routines/ready_screen.dart';
import '../features/routines/run_controller.dart';
import '../features/routines/run_screen.dart';
import 'app_shell.dart';
import 'widgets/states.dart';
import 'dev_tools.dart';
import 'routes.dart';

/// Where [location] (a path) must go instead, or null to allow it. Every
/// navigation passes through here, so these are the app's safety gates:
///
/// - ON-1: until the disclaimer is accepted, only it is reachable. Then,
///   until the first-run intro is finished or skipped, only the intro
///   (D62). After that, onboarding routes go home.
/// - The exercise and coaching routes open only for an exercise on a home
///   card that has coaching data (D16), and only once [content] is loaded
///   and allowed by the content gate (D19).
/// - The routine builder (R4) opens only once the content gate allows the
///   app to run, for a new routine, a positive routine id or a preset id;
///   the builder itself goes home if that routine or preset is not there.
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
  if (onboarding.showIntro) {
    return location == Routes.intro ? null : Routes.intro;
  }
  if (location.startsWith(Routes.onboardingPrefix)) return Routes.home;

  for (final prefix in [Routes.exercisePrefix, Routes.coachPrefix]) {
    if (location.startsWith(prefix)) {
      final id = location.substring(prefix.length);
      return homeExercise(content, id) == null ? Routes.home : null;
    }
  }
  if (location == Routes.newRoutine ||
      location.startsWith(Routes.routinePrefix) ||
      location.startsWith(Routes.presetPrefix)) {
    return content is HomeContentReady && _builderPathAllowed(location)
        ? null
        : Routes.home;
  }
  const known = {
    Routes.home,
    Routes.exercises,
    Routes.pickExercise,
    Routes.history,
    Routes.about,
    Routes.run,
    Routes.ready,
    Routes.dev,
  };
  return known.contains(location) ? null : Routes.home;
}

bool _builderPathAllowed(String location) {
  if (location == Routes.newRoutine) return true;
  if (location.startsWith(Routes.routinePrefix)) {
    final id = int.tryParse(location.substring(Routes.routinePrefix.length));
    return id != null && id > 0;
  }
  final id = location.substring(Routes.presetPrefix.length);
  return id.isNotEmpty && !id.contains('/');
}

/// The content gate and [exerciseId]'s catalogue entry and coaching data,
/// if [content] may run and [exerciseId] is on a home card with coaching
/// data (D16); otherwise null.
({
  HomeContentReady gate,
  CatalogueExercise catalogue,
  ExerciseDefinition exercise,
  BodyPart bodyPart,
  Dose defaultDose,
})?
homeExercise(HomeContentGate? content, String exerciseId) {
  if (content is! HomeContentReady) return null;
  final c = content.content;
  final found = libraryExercise(c, exerciseId);
  if (found == null) return null;
  return (
    gate: content,
    catalogue: found.catalogue,
    exercise: found.exercise,
    bodyPart: found.bodyParts.first,
    defaultDose: Dose.defaultFor(found.catalogue, c.catalogue.timing),
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run the redirect whenever onboarding or the content gate changes.
  // Only the onboarding fields the redirect reads: storing the
  // camera-privacy note during coaching (D28) must not refresh the router,
  // which would drop the pending push of the coaching route, so Start would
  // stop working.
  final refresh = ValueNotifier(0);
  ref
    ..listen(
      onboardingControllerProvider.select((s) => (s.isComplete, s.showIntro)),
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
      GoRoute(
        path: Routes.intro,
        pageBuilder: (_, state) => _onboardingPage(state, const IntroScreen()),
      ),
      // The tabs (D51): each branch keeps its own stack. Until R4 and R5,
      // Home and History are the screens they were.
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
              GoRoute(
                path: Routes.about,
                builder: (_, _) => const AboutScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.exercises,
                builder: (_, _) => const ExercisesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.history,
                builder: (_, _) => const HistoryScreen(),
              ),
            ],
          ),
        ],
      ),
      // Above the shell, with no tab bar.
      GoRoute(
        path: Routes.newRoutine,
        builder: (_, _) => const _BuilderRoute(),
      ),
      GoRoute(
        path: Routes.routinePattern,
        builder: (_, state) => _BuilderRoute(
          routineId: int.parse(state.pathParameters['routineId']!),
        ),
      ),
      GoRoute(
        path: Routes.presetPattern,
        builder: (_, state) =>
            _BuilderRoute(presetId: state.pathParameters['presetId']),
      ),
      GoRoute(
        path: Routes.pickExercise,
        builder: (_, _) => const ExercisesScreen(pickMode: true),
      ),
      GoRoute(
        path: Routes.exercisePattern,
        builder: (_, state) {
          final found = homeExercise(
            content(),
            state.pathParameters['exerciseId']!,
          );
          // The redirect only lets this route open for a library exercise;
          // the gate does not change once loaded, so this is only a
          // fallback.
          if (found == null) return const SizedBox.shrink();
          return ExerciseScreen(
            catalogue: found.catalogue,
            exercise: found.exercise,
            bodyPart: found.bodyPart.label,
            defaultDose: found.defaultDose,
            showPlaceholderBanner: found.gate.showPlaceholderBanner,
          );
        },
      ),
      GoRoute(
        path: Routes.coachPattern,
        builder: (_, state) {
          final id = state.pathParameters['exerciseId']!;
          final found = homeExercise(content(), id);
          // The redirect only lets this route open for a library exercise.
          if (found == null) return const SizedBox.shrink();
          // The dose set on the exercise screen (RO-1), or the default. A
          // dose of the wrong kind (a hold for a reps exercise, or the other
          // way round) is a caller's bug; the default is used instead.
          final dose = switch (state.extra) {
            final Dose d when d.isHold == found.defaultDose.isHold => d,
            _ => found.defaultDose,
          };
          return _SingleRunRoute(
            exercise: (catalogue: found.catalogue, exercise: found.exercise),
            dose: dose,
          );
        },
      ),
      // A routine run (R3). The route's `extra` is the RoutineRunRequest;
      // without one (or with a step not in the library) it goes home.
      GoRoute(
        path: Routes.run,
        builder: (_, state) => switch (state.extra) {
          final RoutineRunRequest r when _runnable(content(), r) => _RunRoute(
            request: r,
          ),
          _ => const _GoHome(),
        },
      ),
      // Ready (R7): the order of a routine run, before it starts. Like the
      // run, without a runnable request it goes home.
      GoRoute(
        path: Routes.ready,
        builder: (_, state) => switch (state.extra) {
          final RoutineRunRequest r when _runnable(content(), r) =>
            RoutineReadyScreen(request: r),
          _ => const _GoHome(),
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

/// Whether every step of [request] is a library exercise the content
/// gate allows (D16, D19): the same check as the coaching route's.
bool _runnable(HomeContentGate? content, RoutineRunRequest request) => request
    .routine
    .steps
    .every((s) => homeExercise(content, s.exerciseId) != null);

/// Runs [request] (R3). A single exercise returns to its exercise screen
/// when it ends (developer's decision, 6 Dec); a routine goes home after
/// its summary.
class _RunRoute extends StatelessWidget {
  const _RunRoute({required this.request});

  final RoutineRunRequest request;

  @override
  Widget build(BuildContext context) => RoutineRunScreen(
    request: request,
    onLeave: ({required saved}) {
      if (!saved) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text("Part of this run couldn't be saved to History."),
          ),
        );
      }
      if (!request.single) {
        context.go(Routes.home);
      } else if (context.canPop()) {
        context.pop();
      } else {
        context.go(Routes.exercise(request.routine.steps.single.exerciseId));
      }
    },
  );
}

/// A single exercise as a one-step run (RO-1). The request is built once:
/// the run's provider is keyed by the request's identity, and go_router may
/// call the page builder again mid-run, which must not start a new run.
class _SingleRunRoute extends StatefulWidget {
  const _SingleRunRoute({required this.exercise, required this.dose});

  final RunExercise exercise;
  final Dose dose;

  @override
  State<_SingleRunRoute> createState() => _SingleRunRouteState();
}

class _SingleRunRouteState extends State<_SingleRunRoute> {
  late final _request = RoutineRunRequest.single(widget.exercise, widget.dose);

  @override
  Widget build(BuildContext context) => _RunRoute(request: _request);
}

/// The routine builder (R4) for a new routine, stored routine [routineId]
/// or preset [presetId]. It waits for the routines to load, then keeps the
/// builder it first opened: a save or delete reloads the list as the
/// builder closes, which must not swap the screen under it. A routine or
/// preset that is not there goes home.
class _BuilderRoute extends ConsumerStatefulWidget {
  const _BuilderRoute({this.routineId, this.presetId});

  final int? routineId;
  final String? presetId;

  @override
  ConsumerState<_BuilderRoute> createState() => _BuilderRouteState();
}

class _BuilderRouteState extends ConsumerState<_BuilderRoute> {
  Widget? _screen;

  @override
  Widget build(BuildContext context) {
    if (_screen case final s?) return s;
    final gate = ref.watch(homeContentGateProvider).value;
    // The redirect only lets this route open once the gate allows it.
    if (gate is! HomeContentReady) return const _GoHome();
    final BuilderSubject? subject;
    if (widget.routineId case final id?) {
      final routines = ref.watch(savedRoutinesProvider);
      if (routines.isLoading && !routines.hasValue) {
        return const Scaffold(body: LoadingState());
      }
      final found = routines.value?.where((r) => r.id == id).firstOrNull;
      subject = found == null ? null : SavedRoutine(found);
    } else if (widget.presetId case final id?) {
      final catalogue = ref.watch(presetCatalogueProvider);
      if (catalogue.isLoading && !catalogue.hasValue) {
        return const Scaffold(body: LoadingState());
      }
      final found = ref
          .watch(availablePresetsProvider)
          .where((p) => p.id == id)
          .firstOrNull;
      subject = found == null ? null : PresetRoutine(found);
    } else {
      subject = const NewRoutine();
    }
    if (subject == null) return const _GoHome();
    // A stored routine naming an exercise no longer in the library (content
    // changed since it was saved) cannot be shown or run: go home.
    final steps = switch (subject) {
      SavedRoutine(:final routine) => routine.steps,
      PresetRoutine(:final preset) => preset.routine.steps,
      NewRoutine() => const <RoutineStep>[],
    };
    if (steps.any((s) => libraryExercise(gate.content, s.exerciseId) == null)) {
      return const _GoHome();
    }
    return _screen = RoutineBuilderScreen(
      content: gate.content,
      subject: subject,
    );
  }
}

/// Goes home as soon as it is shown: a run route opened without a run.
class _GoHome extends StatefulWidget {
  const _GoHome();

  @override
  State<_GoHome> createState() => _GoHomeState();
}

class _GoHomeState extends State<_GoHome> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(Routes.home);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
