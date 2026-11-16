import 'intake.dart';

/// The outcome of checking an intake's red-flag answers (IQ-2, NF-7).
///
/// Only [screenRedFlags] can create these. The rule engine builds a
/// programme only in the branch that holds a [RedFlagsCleared].
sealed class RedFlagScreening {
  const RedFlagScreening._();
}

/// At least one red-flag question was answered "yes".
final class RedFlagsRaised extends RedFlagScreening {
  RedFlagsRaised._(List<String> questionIds)
    : questionIds = List.unmodifiable(questionIds),
      super._();

  /// The questions answered "yes", in questionnaire order. Never empty.
  final List<String> questionIds;
}

/// No "yes" answers, but at least one red-flag question has no answer.
final class RedFlagsUnanswered extends RedFlagScreening {
  RedFlagsUnanswered._(List<String> questionIds)
    : questionIds = List.unmodifiable(questionIds),
      super._();

  /// The unanswered questions, in questionnaire order. Never empty.
  final List<String> questionIds;
}

/// Every red-flag question in the questionnaire was answered "no".
final class RedFlagsCleared extends RedFlagScreening {
  const RedFlagsCleared._() : super._();
}

/// Checks [response] against every red-flag question in [questionnaire].
///
/// A "yes" wins over everything else, including unanswered questions. The
/// result is [RedFlagsCleared] only when every question has an explicit
/// "no"; a questionnaire always has at least one red-flag question.
RedFlagScreening screenRedFlags(
  IntakeQuestionnaire questionnaire,
  IntakeResponse response,
) {
  final raised = <String>[];
  final unanswered = <String>[];
  for (final q in questionnaire.redFlagQuestions) {
    switch (response.redFlagAnswers[q.id]) {
      case true:
        raised.add(q.id);
      case null:
        unanswered.add(q.id);
      case false:
    }
  }
  if (raised.isNotEmpty) return RedFlagsRaised._(raised);
  if (unanswered.isNotEmpty) return RedFlagsUnanswered._(unanswered);
  return const RedFlagsCleared._();
}
