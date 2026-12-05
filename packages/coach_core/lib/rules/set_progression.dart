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

/// How many sets an exercise uses now (D30), and the rated run whose offer
/// the user last answered.
///
/// Stored per exercise ([setsToOffer], [answerOffer]): each exercise starts
/// at [SetProgression.startingSets]. The session-keyed variant of the old
/// flow ([sessionSetsToOffer]) is no longer used by the app since M8; it
/// stays with the rule engine (D43(c)).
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

  /// Sets in the exercise's next run (old flow: sets of each exercise in
  /// the programme's next session).
  final int sets;

  /// The id of the rated [ExerciseEntry] (old flow: session) whose offer
  /// the user accepted or declined, so the same offer is not made again.
  /// Null if no offer was answered.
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

/// The sets to offer for the next run of [exerciseId], or null for no offer
/// (D30, RE-6). Deterministic.
///
/// [lastEntry] is this exercise's latest finished, stored History entry: a
/// run abandoned after it does not hide its offer. An offer is made only
/// when [lastEntry] is a finished, stored (id above 0) entry of
/// [exerciseId] rated Too easy or About right, the user has not yet
/// answered an offer after it, and [level] is below
/// [SetProgression.maxSets]. Too hard, no rating, an unfinished or unsaved
/// entry, or another exercise's entry keep the current sets. The entry must
/// be saved before the offer is shown, so the answer can name its id.
int? setsToOffer({
  required String exerciseId,
  required SetLevel level,
  required ExerciseEntry? lastEntry,
}) {
  if (lastEntry == null ||
      lastEntry.exerciseId != exerciseId ||
      lastEntry.id <= 0 ||
      !lastEntry.isFinished) {
    return null;
  }
  switch (lastEntry.feelRating) {
    case null || FeelRating.tooHard:
      return null;
    case FeelRating.tooEasy || FeelRating.aboutRight:
      break;
  }
  if (level.offerAnsweredAfter == lastEntry.id) return null;
  if (level.sets >= SetProgression.maxSets) return null;
  return level.sets + 1;
}

/// [level] after the user accepted or declined [offered] sets, offered
/// after the entry with id [entryId] (D30). Declining keeps the current
/// sets; either answer stops the same offer being made again.
///
/// Throws [ArgumentError] if [entryId] is not a stored entry's id (above
/// 0), or [offered] is not one more than [level]'s sets or is above
/// [SetProgression.maxSets].
SetLevel answerOffer(
  SetLevel level, {
  required int entryId,
  required int offered,
  required bool accepted,
}) {
  if (entryId <= 0) {
    throw ArgumentError.value(entryId, 'entryId', 'entry not stored yet');
  }
  if (offered != level.sets + 1 || offered > SetProgression.maxSets) {
    throw ArgumentError.value(offered, 'offered', 'not an offer for $level');
  }
  return SetLevel(
    sets: accepted ? offered : level.sets,
    offerAnsweredAfter: entryId,
  );
}

/// Old flow, removed in M8: the sets of each exercise to offer for the
/// next session of [programmeId], or null for no offer (D30, RE-6).
/// Deterministic. The new flow uses [setsToOffer].
///
/// The rating is per session, the single question D30 asks. An offer is
/// made only when [lastSession] (the newest session, finished or not) is a
/// finished session of this programme rated Too easy or About right, the
/// user has not yet answered an offer after it, [level] is below
/// [SetProgression.maxSets], and the larger programme still [fits] the
/// user's session time (RE-4). Too hard, no rating, an unfinished session
/// or another programme's session keep the current sets.
int? sessionSetsToOffer({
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

/// Old flow, removed in M8: [level] after the user accepted or declined
/// [offered] sets, offered after session [sessionId] (D30). The new flow
/// uses [answerOffer]. Declining keeps the current sets; either
/// answer stops the same offer being made again.
///
/// Throws [ArgumentError] if [offered] is not one more than [level]'s sets,
/// or is above [SetProgression.maxSets].
SetLevel sessionAnswerOffer(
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
