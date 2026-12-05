import '../coaching/coaching_session.dart';
import '../coaching/json_read.dart';
import '../coaching/live_coach.dart';
import '../coaching/measurement.dart';
import '../rules/intake.dart';
import '../rules/programme.dart';
import '../rules/set_progression.dart';

/// A generated programme as stored (spec section 8): the [intake] it came
/// from, an [id] and when it was created. The rule-table version is part of
/// [programme] (RE-5, D18).
///
/// Only programmes the rule engine generated are stored. A red-flag result
/// is never stored (PR #7): it gives no programme.
final class SavedProgramme {
  SavedProgramme({
    required this.id,
    required this.createdAt,
    required this.intake,
    required this.programme,
  }) {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'must not be empty');
  }

  final String id;
  final DateTime createdAt;
  final IntakeResponse intake;
  final Programme programme;

  /// The programme rule table the programme was built from (RE-5).
  String get ruleTableVersion => programme.ruleTableVersion;
}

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
    SelfReportedSide? selfReported,
  }) => CompletedSet(
    exerciseId: summary.exerciseId,
    exerciseName: exerciseName,
    startedAt: startedAt,
    finishedAt: finishedAt,
    isHold: summary.isHold,
    reps: summary.reps,
    held: summary.held,
    coachedSide: coachedSide,
    selfReported: selfReported,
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
  /// coached side's only. Numbered from 1. Unmodifiable.
  final List<RepResult> reps;

  /// Time in position, for a hold, as measured (coached side only).
  final Duration held;

  /// For a per-side exercise, the side the camera coached (D29); null
  /// otherwise. The reps, hold time and form events above are this side's.
  final Side? coachedSide;

  /// For a per-side exercise, the side the camera did not coach (D29),
  /// once the user tapped Done or Skip; null before that and for other
  /// exercises. Never measured: it adds no reps or form events above.
  final SelfReportedSide? selfReported;

  /// Counts as one of the exercise's prescribed sets: a per-side set only
  /// once the other side is reported done (D29: Skip, or closing the app
  /// before Done, keeps the coached side's work without crediting the set).
  bool get countsAsFullSet => switch (selfReported) {
    final other? => other.done,
    null => coachedSide == null,
  };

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
  );

  /// The set as the programme screen shows it.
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
  };
}

/// What the user reported for the uncoached side of a per-side set (D29).
enum OtherSide {
  /// Not a per-side set.
  notPerSide,

  /// The user tapped Done: the set counts in full.
  done,

  /// The user tapped Skip.
  skipped,

  /// Neither, yet: the app closed or the user left before answering.
  notReported,
}

/// One exercise as the user did it from its exercise screen: one History
/// entry with 1 to [SetProgression.maxSets] sets (D40, D43(e)). Replaced
/// the programme session ([SessionRecord]) when the old flow was removed
/// (M8).
///
/// Holds no landmarks or frames (NF-4).
final class ExerciseEntry {
  /// Throws [ArgumentError] if [id] is negative, [sets] has fewer than 1 or
  /// more than [SetProgression.maxSets] sets or a set of another exercise,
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
    if (this.sets.isEmpty || this.sets.length > SetProgression.maxSets) {
      throw ArgumentError.value(
        sets.length,
        'sets',
        'must have 1 to ${SetProgression.maxSets} sets',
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

  /// Reps across all sets, as the camera counted them (coached side only
  /// for a per-side exercise).
  int get totalReps => sets.fold(0, (n, s) => n + s.reps.length);

  /// Reps across all sets with no form rule flagged.
  int get cleanReps =>
      sets.fold(0, (n, s) => n + s.reps.where((r) => !r.flagged).length);

  /// What the user reported for the uncoached side of each set, in set
  /// order (D29).
  List<OtherSide> get otherSides => [
    for (final s in sets)
      switch ((s.coachedSide, s.selfReported)) {
        (null, null) => OtherSide.notPerSide,
        (_, null) => OtherSide.notReported,
        (_, final r?) => r.done ? OtherSide.done : OtherSide.skipped,
      },
  ];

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

/// One workout (spec section 8, Session): the sets done for one programme,
/// in the order they were done. Old flow: removed in M8, replaced by
/// [ExerciseEntry] (D40).
final class SessionRecord {
  SessionRecord({
    required this.id,
    required this.programmeId,
    required this.startedAt,
    required this.completed,
    required List<CompletedSet> sets,
    this.finishedAt,
    this.feelRating,
  }) : sets = List.unmodifiable(sets);

  final int id;
  final String programmeId;
  final DateTime startedAt;

  /// Every exercise of the programme had all its sets done.
  final bool completed;

  /// When the user tapped Finish session (D28), or null while the session
  /// is open. A finished session takes no more sets.
  final DateTime? finishedAt;

  /// The user's answer to "How did that feel?" on the summary (D30), or
  /// null if they did not answer.
  final FeelRating? feelRating;

  /// In the order they were done. Unmodifiable.
  final List<CompletedSet> sets;

  /// When the last set ended, or [startedAt] if there is none.
  DateTime get endedAt => sets.isEmpty
      ? startedAt
      : sets.map((s) => s.finishedAt).reduce((a, b) => a.isAfter(b) ? a : b);

  Duration get duration => endedAt.difference(startedAt);

  /// The sets of each exercise, by exercise id, in order.
  Map<String, List<ExerciseSummary>> get setsByExercise {
    final out = <String, List<ExerciseSummary>>{};
    for (final s in sets) {
      (out[s.exerciseId] ??= []).add(s.summary);
    }
    return out;
  }

  SessionRecord copyWith({
    int? id,
    bool? completed,
    List<CompletedSet>? sets,
    DateTime? finishedAt,
    FeelRating? feelRating,
  }) => SessionRecord(
    id: id ?? this.id,
    programmeId: programmeId,
    startedAt: startedAt,
    completed: completed ?? this.completed,
    sets: sets ?? this.sets,
    finishedAt: finishedAt ?? this.finishedAt,
    feelRating: feelRating ?? this.feelRating,
  );

  /// For comparison in tests and debugging.
  Map<String, Object?> toJson() => {
    'id': id,
    'programmeId': programmeId,
    'startedAtUs': startedAt.microsecondsSinceEpoch,
    'completed': completed,
    'finishedAtUs': finishedAt?.microsecondsSinceEpoch,
    'feelRating': feelRating?.name,
    'sets': [for (final s in sets) s.toJson()],
  };
}

/// Whether a set done at [at] for [programmeId] belongs to [current]: the
/// same programme on the same calendar day (local time), and not yet
/// finished (D28). Otherwise it starts a new session.
bool continuesSession(
  SessionRecord? current, {
  required String programmeId,
  required DateTime at,
}) {
  if (current == null || current.programmeId != programmeId) return false;
  if (current.finishedAt != null) return false;
  final a = current.startedAt.toLocal();
  final b = at.toLocal();
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Whether [sets] cover every exercise of [programme] with at least its
/// prescribed number of sets that count in full. False for a programme with no exercises.
bool coversProgramme(Programme programme, Iterable<CompletedSet> sets) {
  if (programme.exercises.isEmpty) return false;
  final done = _fullSets(sets);
  return programme.exercises.every((e) => (done[e.exerciseId] ?? 0) >= e.sets);
}

/// What the programme screen offers as its one main action (D28).
sealed class NextStep {
  const NextStep();
}

/// Coach set [setNumber] of [exercise]. [setNumber] is 1 for an exercise
/// not started yet: after another exercise's sets, that is the next
/// exercise.
final class DoSet extends NextStep {
  const DoSet(this.exercise, this.setNumber);

  final ProgrammeExercise exercise;
  final int setNumber;

  @override
  bool operator ==(Object other) =>
      other is DoSet &&
      other.exercise == exercise &&
      other.setNumber == setNumber;

  @override
  int get hashCode => Object.hash(exercise, setNumber);

  @override
  String toString() => 'DoSet(${exercise.exerciseId}, $setNumber)';
}

/// Every exercise has its prescribed sets: end the session.
final class FinishSession extends NextStep {
  const FinishSession();

  @override
  bool operator ==(Object other) => other is FinishSession;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'FinishSession()';
}

/// The main action after [sets] (in the order done) of today's session on
/// [programme] (D28): the next set of the exercise done last while it has
/// sets left; then the first exercise, in programme order, with sets left;
/// once every exercise has its sets, [FinishSession]. Null for a programme
/// with no exercises.
///
/// Every set done counts here, in full or not: after a per-side set whose
/// other side was skipped (D29), the main action moves on rather than
/// offering that set again. Credit ([coversProgramme], the programme
/// screen's "N of M sets done") still counts only full sets.
NextStep? nextStep(Programme programme, Iterable<CompletedSet> sets) {
  if (programme.exercises.isEmpty) return null;
  final done = <String, int>{};
  for (final s in sets) {
    done[s.exerciseId] = (done[s.exerciseId] ?? 0) + 1;
  }
  int left(ProgrammeExercise e) => e.sets - (done[e.exerciseId] ?? 0);
  final lastId = sets.isEmpty ? null : sets.last.exerciseId;
  final last = programme.exercises
      .where((e) => e.exerciseId == lastId)
      .firstOrNull;
  final next =
      (last != null && left(last) > 0 ? last : null) ??
      programme.exercises.where((e) => left(e) > 0).firstOrNull;
  if (next == null) return const FinishSession();
  return DoSet(next, (done[next.exerciseId] ?? 0) + 1);
}

/// Sets that count in full, by exercise id.
Map<String, int> _fullSets(Iterable<CompletedSet> sets) {
  final done = <String, int>{};
  for (final s in sets) {
    if (s.countsAsFullSet) done[s.exerciseId] = (done[s.exerciseId] ?? 0) + 1;
  }
  return done;
}

DateTime _readTime(Map<String, Object?> json, String key, String type) =>
    DateTime.fromMicrosecondsSinceEpoch(readInt(json, key, type));
