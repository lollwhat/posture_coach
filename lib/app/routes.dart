/// Route paths.
abstract final class Routes {
  /// Introduction, disclaimer and age on one page (ON-1, ON-2, D28).
  static const welcome = '/onboarding/welcome';
  static const underAge = '/onboarding/under-age';
  static const intake = '/intake';
  static const professionalAdvice = '/professional-advice';
  static const programme = '/programme';

  /// The short summary after Finish session (D28). Opened with the
  /// finished session as its `extra`.
  static const sessionFinished = '/session-finished';

  /// Session history and "Delete all my data" (HE-1, HE-3).
  static const history = '/history';

  /// The posture check (HE-5, D31): side view, 3 captures averaged.
  static const postureCheck = '/posture-check';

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
