import '../history/history_records.dart';

/// The user's answer to "How did that feel?" after a session (D30, RE-6).
/// The user's own rating, never a measurement: it only decides whether the
/// next session offers another set.
enum FeelRating {
  tooEasy,
  aboutRight,
  tooHard;

  /// The rating stored as [name]. Throws [FormatException] for any other
  /// text.
  static FeelRating fromName(String name) => values.firstWhere(
    (r) => r.name == name,
    orElse: () => throw FormatException('Unknown feel rating "$name"'),
  );
}

/// Set progression in v1 (D30): every exercise starts at [startingSets],
/// and v1 stops at [maxSets].
abstract final class SetProgression {
  static const startingSets = 1;
  static const maxSets = 2;
}

/// How many sets of each exercise a programme's sessions use now (D30),
/// and the session whose rating the user last answered an offer for.
///
/// Stored per programme: a new programme starts again at
/// [SetProgression.startingSets] (RE-6).
final class SetLevel {
  /// Throws [ArgumentError] if [sets] is outside 1 to
  /// [SetProgression.maxSets].
  SetLevel({this.sets = SetProgression.startingSets, this.offerAnsweredAfter}) {
    if (sets < SetProgression.startingSets || sets > SetProgression.maxSets) {
      throw ArgumentError.value(
        sets,
        'sets',
        'must be ${SetProgression.startingSets} to ${SetProgression.maxSets}',
      );
    }
  }

  /// Sets of each exercise in the next session.
  final int sets;

  /// The id of the rated session whose offer the user accepted or declined,
  /// so the same offer is not made again. Null if no offer was answered.
  final int? offerAnsweredAfter;

  @override
  bool operator ==(Object other) =>
      other is SetLevel &&
      other.sets == sets &&
      other.offerAnsweredAfter == offerAnsweredAfter;

  @override
  int get hashCode => Object.hash(sets, offerAnsweredAfter);

  @override
  String toString() => 'SetLevel($sets, answered: $offerAnsweredAfter)';
}

/// The sets of each exercise to offer for the next session of
/// [programmeId], or null for no offer (D30, RE-6). Deterministic.
///
/// The rating is per session, the single question D30 asks. An offer is
/// made only when [lastSession] (the newest session, finished or not) is a
/// finished session of this programme rated Too easy or About right, the
/// user has not yet answered an offer after it, [level] is below
/// [SetProgression.maxSets], and the larger programme still [fits] the
/// user's session time (RE-4). Too hard, no rating, an unfinished session
/// or another programme's session keep the current sets.
int? setsToOffer({
  required String programmeId,
  required SetLevel level,
  required SessionRecord? lastSession,
  bool Function(int sets)? fits,
}) {
  if (lastSession == null ||
      lastSession.programmeId != programmeId ||
      lastSession.finishedAt == null) {
    return null;
  }
  switch (lastSession.feelRating) {
    case null || FeelRating.tooHard:
      return null;
    case FeelRating.tooEasy || FeelRating.aboutRight:
      break;
  }
  if (level.offerAnsweredAfter == lastSession.id) return null;
  if (level.sets >= SetProgression.maxSets) return null;
  final offered = level.sets + 1;
  if (fits != null && !fits(offered)) return null;
  return offered;
}

/// [level] after the user accepted or declined [offered] sets, offered
/// after session [sessionId] (D30). Declining keeps the current sets; either
/// answer stops the same offer being made again.
///
/// Throws [ArgumentError] if [offered] is not one more than [level]'s sets,
/// or is above [SetProgression.maxSets].
SetLevel answerOffer(
  SetLevel level, {
  required int sessionId,
  required int offered,
  required bool accepted,
}) {
  if (offered != level.sets + 1 || offered > SetProgression.maxSets) {
    throw ArgumentError.value(offered, 'offered', 'not an offer for $level');
  }
  return SetLevel(
    sets: accepted ? offered : level.sets,
    offerAnsweredAfter: sessionId,
  );
}
