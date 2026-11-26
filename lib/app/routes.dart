/// Route paths.
abstract final class Routes {
  static const disclaimer = '/onboarding/disclaimer';
  static const age = '/onboarding/age';
  static const underAge = '/onboarding/under-age';
  static const privacy = '/onboarding/privacy';
  static const intake = '/intake';
  static const professionalAdvice = '/professional-advice';
  static const programme = '/programme';

  /// Session history and "Delete all my data" (HE-1, HE-3).
  static const history = '/history';

  /// About and credits, including the Open Government Licence statement.
  static const about = '/about';

  /// Live coaching for one exercise of the programme: [coach] gives the
  /// path for an exercise id.
  static const coachPattern = '/coach/:exerciseId';
  static const coachPrefix = '/coach/';
  static String coach(String exerciseId) => '$coachPrefix$exerciseId';

  /// Developer screens; only registered in debug and recording builds.
  static const dev = '/dev';

  static const onboardingPrefix = '/onboarding';
}
