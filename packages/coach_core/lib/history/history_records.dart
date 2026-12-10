import '../coaching/coaching_session.dart';
import '../coaching/json_read.dart';
import '../coaching/live_coach.dart';
import '../coaching/measurement.dart';
import '../routines/dose.dart';
import '../rules/feel_rating.dart';

/// The side of a per-side exercise that the camera does not coach (D29):
/// the user did it at their own pace and tapped Done, or tapped Skip.
/// Self-reported: nothing about it was measured, so it has no reps, hold
/// time or form events.
final class SelfReportedSide {
  const SelfReportedSide({required this.side, required this.done});

  /// Reads what [toJson] wrote. Throws [FormatException] if malformed.
  factory SelfReportedSide.fromJson(Map<String, Object?> json) {
    const type = 'Self-reported side';
    return SelfReportedSide(
      side: Side.fromName(readString(json, 'side', type)),
      done: switch (json['done']) {
        final bool b => b,
        _ => throw FormatException('$type: "done" must be true or false'),
      },
    );
  }

  /// The uncoached side.
  final Side side;

  /// The user tapped Done (true) or Skip (false).
  final bool done;

  Map<String, Object?> toJson() => {'side': side.name, 'done': done};

  @override
  bool operator ==(Object other) =>
      other is SelfReportedSide && other.side == side && other.done == done;

  @override
  int get hashCode => Object.hash(side, done);

  @override
  String toString() => 'SelfReportedSide(${side.name}, done: $done)';
}

/// One coached set (spec section 8, ExerciseResult): when it was done, reps
/// or hold time, and each rep's form flags with rule ids (FC-7, HE-1).
///
/// Holds no landmarks or frames (NF-4).
final class CompletedSet {
  CompletedSet({
    required this.exerciseId,
    required this.exerciseName,
    required this.startedAt,
    required this.finishedAt,
    required this.isHold,
    required List<RepResult> reps,
    required this.held,
    this.coachedSide,
    this.selfReported,
    this.secondSide,
  }) : reps = List.unmodifiable(reps) {
    if (finishedAt.isBefore(startedAt)) {
      throw ArgumentError.value(finishedAt, 'finishedAt', 'before startedAt');
    }
    if (selfReported != null &&
        coachedSide != null &&
        selfReported!.side == coachedSide) {
      throw ArgumentError.value(
        selfReported,
        'selfReported',
        'must be the side that was not coached',
      );
    }
    if (secondSide case final second?) {
      if (coachedSide == null ||
          second.coachedSide != coachedSide!.other ||
          second.exerciseId != exerciseId ||
          second.isHold != isHold ||
          second.secondSide != null ||
          second.selfReported != null ||
          selfReported != null) {
        throw ArgumentError.value(
          secondSide,
          'secondSide',
          'must be the other coached side of the same exercise, with no '
              'self-reported side',
        );
      }
    }
    for (var i = 0; i < this.reps.length; i++) {
      if (this.reps[i].number != i + 1) {
        throw ArgumentError.value(reps, 'reps', 'must be numbered 1, 2, …');
      }
    }
  }

  /// [summary] as done between [startedAt] and [finishedAt]. For a
  /// per-side exercise, [coachedSide] is the side the camera coached (D29).
  factory CompletedSet.of(
    ExerciseSummary summary, {
    required String exerciseName,
    required DateTime startedAt,
    required DateTime finishedAt,
    Side? coachedSide,
  }) => CompletedSet(
    exerciseId: summary.exerciseId,
    exerciseName: exerciseName,
    startedAt: startedAt,
    finishedAt: finishedAt,
    isHold: summary.isHold,
    reps: summary.reps,
    held: summary.held,
    coachedSide: coachedSide,
  );

  /// Reads what [toJson] wrote. Throws [FormatException] if malformed.
  factory CompletedSet.fromJson(Map<String, Object?> json) {
    const type = 'Completed set';
    return CompletedSet(
      exerciseId: readString(json, 'exerciseId', type),
      exerciseName: readString(json, 'exerciseName', type),
      startedAt: _readTime(json, 'startedAtUs', type),
      finishedAt: _readTime(json, 'finishedAtUs', type),
      isHold: switch (json['isHold']) {
        final bool b => b,
        _ => throw FormatException('$type: "isHold" must be true or false'),
      },
      held: Duration(microseconds: readInt(json, 'heldUs', type)),
      reps: [
        for (final r in readMaps(json, 'reps', type))
          RepResult(
            number: readInt(r, 'number', 'Rep'),
            completedAt: Duration(microseconds: readInt(r, 'atUs', 'Rep')),
            flaggedRules: readStrings(r, 'flaggedRules', 'Rep'),
          ),
      ],
      coachedSide: switch (json['coachedSide']) {
        null => null,
        final String name => Side.fromName(name),
        _ => throw const FormatException(
          '$type: "coachedSide" must be a side name',
        ),
      },
      selfReported: switch (json['selfReported']) {
        null => null,
        final Map<String, Object?> m => SelfReportedSide.fromJson(m),
        _ => throw const FormatException(
          '$type: "selfReported" must be an object',
        ),
      },
      secondSide: switch (json['secondSide']) {
        null => null,
        final Map<String, Object?> m => CompletedSet.fromJson(m),
        _ => throw const FormatException(
          '$type: "secondSide" must be an object',
        ),
      },
    );
  }

  final String exerciseId;

  /// The name shown when the set was done, kept so history reads the same
  /// after the content changes.
  final String exerciseName;

  /// When the coaching screen opened.
  final DateTime startedAt;

  /// When the set ended.
  final DateTime finishedAt;

  final bool isHold;

  /// Every completed rep with the form rules that fired during it (FC-7),
  /// as the camera measured them. For a per-side exercise, these are the
  /// coached side's only ([coachedSide]); a second coached side's are in
  /// [secondSide] ([allReps] has both). Numbered from 1. Unmodifiable.
  final List<RepResult> reps;

  /// Time in position, for a hold, as measured ([coachedSide] only;
  /// [allHeld] adds [secondSide]).
  final Duration held;

  /// For a per-side exercise, the side the camera coached (D29); null
  /// otherwise. The reps, hold time and form events above are this side's.
  final Side? coachedSide;

  /// For a per-side exercise, the side the camera did not coach (D29),
  /// once the user tapped Done or Skip; null before that and for other
  /// exercises. Never measured: it adds no reps or form events above.
  final SelfReportedSide? selfReported;

  /// For an exercise coached on both sides (R6, D53), the right side as
  /// the camera coached it, once it ended: its own reps (numbered from 1),
  /// hold time and form events, with [coachedSide] the other side. Null
  /// before that and for other exercises. Never with [selfReported].
  final CompletedSet? secondSide;

  /// Reps on every coached side: [reps], then [secondSide]'s.
  List<RepResult> get allReps => [...reps, ...?secondSide?.reps];

  /// Time held on every coached side: [held] plus [secondSide]'s.
  Duration get allHeld => held + (secondSide?.held ?? Duration.zero);

  /// Nothing was done in this set: no rep or hold time on any coached side,
  /// and no side reported done (a Skip does not count). Such a set is not
  /// stored (polish, developer's decision 10 Dec), so History never lists
  /// a set the user stopped before its first rep.
  bool get isEmpty =>
      summary.nothingDone &&
      (secondSide?.summary.nothingDone ?? true) &&
      !(selfReported?.done ?? false);

  /// This set with its second coached side (R6).
  CompletedSet withSecondSide(CompletedSet second) => CompletedSet(
    exerciseId: exerciseId,
    exerciseName: exerciseName,
    startedAt: startedAt,
    finishedAt: finishedAt,
    isHold: isHold,
    reps: reps,
    held: held,
    coachedSide: coachedSide,
    selfReported: selfReported,
    secondSide: second,
  );

  /// This set with the other side as the user reported it (D29).
  CompletedSet withOtherSide(SelfReportedSide other) => CompletedSet(
    exerciseId: exerciseId,
    exerciseName: exerciseName,
    startedAt: startedAt,
    finishedAt: finishedAt,
    isHold: isHold,
    reps: reps,
    held: held,
    coachedSide: coachedSide,
    selfReported: other,
    secondSide: secondSide,
  );

  /// The set as History shows it.
  ExerciseSummary get summary => ExerciseSummary(
    exerciseId: exerciseId,
    isHold: isHold,
    reps: reps,
    held: held,
  );

  /// For storage and comparison; [CompletedSet.fromJson] reads it back,
  /// with times in local time.
  Map<String, Object?> toJson() => {
    'exerciseId': exerciseId,
    'exerciseName': exerciseName,
    'startedAtUs': startedAt.microsecondsSinceEpoch,
    'finishedAtUs': finishedAt.microsecondsSinceEpoch,
    'isHold': isHold,
    'heldUs': held.inMicroseconds,
    'reps': [
      for (final r in reps)
        {
          'number': r.number,
          'atUs': r.completedAt.inMicroseconds,
          'flaggedRules': r.flaggedRules,
        },
    ],
    'coachedSide': coachedSide?.name,
    'selfReported': selfReported?.toJson(),
    'secondSide': secondSide?.toJson(),
  };
}

/// One exercise as the user did it from its exercise screen: one History
/// entry with 1 to [DoseLimits.maxSets] sets (D40, D43(e), D52).
///
/// Holds no landmarks or frames (NF-4).
final class ExerciseEntry {
  /// Throws [ArgumentError] if [id] is negative, [sets] has fewer than 1 or
  /// more than [DoseLimits.maxSets] sets or a set of another exercise,
  /// or [finishedAt] is before [startedAt].
  ExerciseEntry({
    this.id = 0,
    required this.exerciseId,
    required this.exerciseName,
    required this.startedAt,
    required List<CompletedSet> sets,
    this.finishedAt,
    this.feelRating,
  }) : sets = List.unmodifiable(sets) {
    if (id < 0) throw ArgumentError.value(id, 'id', 'must not be negative');
    if (exerciseId.isEmpty) {
      throw ArgumentError.value(exerciseId, 'exerciseId', 'must not be empty');
    }
    if (this.sets.isEmpty || this.sets.length > DoseLimits.maxSets) {
      throw ArgumentError.value(
        sets.length,
        'sets',
        'must have 1 to ${DoseLimits.maxSets} sets',
      );
    }
    for (final s in this.sets) {
      if (s.exerciseId != exerciseId) {
        throw ArgumentError.value(
          s.exerciseId,
          'sets',
          'a set of another exercise in an entry for $exerciseId',
        );
      }
    }
    if (finishedAt case final f? when f.isBefore(startedAt)) {
      throw ArgumentError.value(finishedAt, 'finishedAt', 'before startedAt');
    }
  }

  /// The storage id, or 0 until stored.
  final int id;

  final String exerciseId;

  /// The name shown when the exercise was done, kept so history reads the
  /// same after the content changes.
  final String exerciseName;

  /// When the first set started.
  final DateTime startedAt;

  /// When the run ended, or null while it is still going.
  final DateTime? finishedAt;

  /// The sets in the order done. Unmodifiable.
  final List<CompletedSet> sets;

  /// The user's answer to "How did that feel?" (D30), or null if they did
  /// not answer.
  final FeelRating? feelRating;

  bool get isFinished => finishedAt != null;

  /// Reps across all sets, as the camera counted them: every coached side
  /// (R6), never a self-reported one (D29).
  int get totalReps => sets.fold(0, (n, s) => n + s.allReps.length);

  /// Reps across all sets with no form rule flagged.
  int get cleanReps =>
      sets.fold(0, (n, s) => n + s.allReps.where((r) => !r.flagged).length);

  ExerciseEntry copyWith({
    int? id,
    List<CompletedSet>? sets,
    DateTime? finishedAt,
    FeelRating? feelRating,
  }) => ExerciseEntry(
    id: id ?? this.id,
    exerciseId: exerciseId,
    exerciseName: exerciseName,
    startedAt: startedAt,
    sets: sets ?? this.sets,
    finishedAt: finishedAt ?? this.finishedAt,
    feelRating: feelRating ?? this.feelRating,
  );

  /// For comparison in tests and debugging.
  Map<String, Object?> toJson() => {
    'id': id,
    'exerciseId': exerciseId,
    'exerciseName': exerciseName,
    'startedAtUs': startedAt.microsecondsSinceEpoch,
    'finishedAtUs': finishedAt?.microsecondsSinceEpoch,
    'feelRating': feelRating?.name,
    'sets': [for (final s in sets) s.toJson()],
  };
}

DateTime _readTime(Map<String, Object?> json, String key, String type) =>
    DateTime.fromMicrosecondsSinceEpoch(readInt(json, key, type));
