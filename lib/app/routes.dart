/// Route paths.
abstract final class Routes {
  /// The disclaimer with its safety advice (ON-1, D43(g)); the whole of
  /// onboarding since M8.
  static const disclaimer = '/onboarding/disclaimer';

  /// One card per body part, each expanding to its exercises (D40,
  /// D43(b)).
  static const home = '/';

  /// One exercise before coaching: instructions, learn note, set offer and
  /// Start. [exercise] gives the path for an exercise id.
  static const exercisePattern = '/exercise/:exerciseId';
  static const exercisePrefix = '/exercise/';
  static String exercise(String exerciseId) => '$exercisePrefix$exerciseId';

  /// Exercise history and "Delete all my data" (HE-1, HE-3).
  static const history = '/history';

  /// About and credits, including the Open Government Licence statement.
  static const about = '/about';

  /// Live coaching for one exercise: [coach] gives the path for an
  /// exercise id.
  static const coachPattern = '/coach/:exerciseId';
  static const coachPrefix = '/coach/';
  static String coach(String exerciseId) => '$coachPrefix$exerciseId';

  /// Developer screens; only registered in debug and recording builds.
  static const dev = '/dev';

  static const onboardingPrefix = '/onboarding';
}
