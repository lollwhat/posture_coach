/// Route paths.
abstract final class Routes {
  /// The disclaimer with its safety advice (ON-1, D43(g)); the whole of
  /// onboarding since M8.
  static const disclaimer = '/onboarding/disclaimer';

  /// The Home tab (D51). Until R4, one card per body part, each expanding
  /// to its exercises (D40, D43(b)).
  static const home = '/';

  /// The Exercises tab: the library, filtered by body part (D51, HO-1).
  static const exercises = '/exercises';

  /// The library in pick mode, full screen above the shell: it closes with
  /// the chosen exercise id (`context.push<String>(pickExercise)`), for the
  /// routine builder's Add exercise (R4).
  static const pickExercise = '/pick-exercise';

  /// One exercise before coaching: demonstration, dose, setup and learn
  /// note, the stop note and Start (D51, D52). [exercise] gives the path
  /// for an exercise id.
  static const exercisePattern = '/exercise/:exerciseId';
  static const exercisePrefix = '/exercise/';
  static String exercise(String exerciseId) => '$exercisePrefix$exerciseId';

  /// The History tab: exercise history and "Delete all my data" (HE-1,
  /// HE-3).
  static const history = '/history';

  /// About and credits (bundled font licences).
  static const about = '/about';

  /// Live coaching for one exercise: [coach] gives the path for an
  /// exercise id. The route's `extra` may carry the `Dose` to run (RO-1);
  /// without one, the catalogue default.
  static const coachPattern = '/coach/:exerciseId';
  static const coachPrefix = '/coach/';
  static String coach(String exerciseId) => '$coachPrefix$exerciseId';

  /// A routine run (R3, D51): change-overs, coaching and the routine
  /// summary. The route's `extra` must be the `RoutineRunRequest`;
  /// without one it goes home.
  static const run = '/run';

  /// Developer screens; only registered in debug and recording builds.
  static const dev = '/dev';

  static const onboardingPrefix = '/onboarding';
}
