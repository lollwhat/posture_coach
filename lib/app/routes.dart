/// Route paths.
abstract final class Routes {
  /// The disclaimer with its safety advice (ON-1, D43(g)); the whole of
  /// onboarding since M8.
  static const disclaimer = '/onboarding/disclaimer';

  /// The first-run intro (D62): three cards after the disclaimer, shown
  /// once.
  static const intro = '/onboarding/intro';

  /// The Home tab (D51, R4): the week, the routine card, presets and the
  /// user's routines.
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

  /// The History tab: routine runs and exercise history (HE-1, R5).
  static const history = '/history';

  /// About and credits (bundled font licences), and "Delete all my data"
  /// (HE-3, moved here from History by D62).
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

  /// Ready (R7): a routine of more than one step, to reorder before
  /// [run]. The route's `extra` must be the `RoutineRunRequest`; without
  /// one it goes home. Start replaces it with [run].
  static const ready = '/ready';

  /// The routine builder (R4) for a new routine, above the shell.
  static const newRoutine = '/routines/new';

  /// The routine builder for a stored routine: [routine] gives the path
  /// for its id.
  static const routinePattern = '/routines/:routineId';
  static const routinePrefix = '/routines/';
  static String routine(int id) => '$routinePrefix$id';

  /// The routine builder for a preset (RO-3): [preset] gives the path for
  /// its id. A change is saved as a copy.
  static const presetPattern = '/presets/:presetId';
  static const presetPrefix = '/presets/';
  static String preset(String id) => '$presetPrefix$id';

  /// Developer screens; only registered in debug and recording builds.
  static const dev = '/dev';

  static const onboardingPrefix = '/onboarding';
}
