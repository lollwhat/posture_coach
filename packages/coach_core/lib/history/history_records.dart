import '../coaching/coaching_session.dart';
import '../coaching/json_read.dart';
import '../coaching/live_coach.dart';
import '../rules/intake.dart';
import '../rules/programme.dart';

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
  }) : reps = List.unmodifiable(reps) {
    if (finishedAt.isBefore(startedAt)) {
      throw ArgumentError.value(finishedAt, 'finishedAt', 'before startedAt');
    }
    for (var i = 0; i < this.reps.length; i++) {
      if (this.reps[i].number != i + 1) {
        throw ArgumentError.value(reps, 'reps', 'must be numbered 1, 2, …');
      }
    }
  }

  /// [summary] as done between [startedAt] and [finishedAt].
  factory CompletedSet.of(
    ExerciseSummary summary, {
    required String exerciseName,
    required DateTime startedAt,
    required DateTime finishedAt,
  }) => CompletedSet(
    exerciseId: summary.exerciseId,
    exerciseName: exerciseName,
    startedAt: startedAt,
    finishedAt: finishedAt,
    isHold: summary.isHold,
    reps: summary.reps,
    held: summary.held,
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

  /// Every completed rep with the form rules that fired during it (FC-7).
  /// Numbered from 1. Unmodifiable.
  final List<RepResult> reps;

  /// Time in position, for a hold.
  final Duration held;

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
  };
}

/// One workout (spec section 8, Session): the sets done for one programme,
/// in the order they were done.
final class SessionRecord {
  SessionRecord({
    required this.id,
    required this.programmeId,
    required this.startedAt,
    required this.completed,
    required List<CompletedSet> sets,
  }) : sets = List.unmodifiable(sets);

  final int id;
  final String programmeId;
  final DateTime startedAt;

  /// Every exercise of the programme had all its sets done.
  final bool completed;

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

  SessionRecord copyWith({bool? completed, List<CompletedSet>? sets}) =>
      SessionRecord(
        id: id,
        programmeId: programmeId,
        startedAt: startedAt,
        completed: completed ?? this.completed,
        sets: sets ?? this.sets,
      );

  /// For comparison in tests and debugging.
  Map<String, Object?> toJson() => {
    'id': id,
    'programmeId': programmeId,
    'startedAtUs': startedAt.microsecondsSinceEpoch,
    'completed': completed,
    'sets': [for (final s in sets) s.toJson()],
  };
}

/// Whether a set done at [at] for [programmeId] belongs to [current]: the
/// same programme on the same calendar day (local time). Otherwise it
/// starts a new session.
bool continuesSession(
  SessionRecord? current, {
  required String programmeId,
  required DateTime at,
}) {
  if (current == null || current.programmeId != programmeId) return false;
  final a = current.startedAt.toLocal();
  final b = at.toLocal();
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Whether [sets] cover every exercise of [programme] with at least its
/// prescribed number of sets. False for a programme with no exercises.
bool coversProgramme(Programme programme, Iterable<CompletedSet> sets) {
  if (programme.exercises.isEmpty) return false;
  final done = <String, int>{};
  for (final s in sets) {
    done[s.exerciseId] = (done[s.exerciseId] ?? 0) + 1;
  }
  return programme.exercises.every((e) => (done[e.exerciseId] ?? 0) >= e.sets);
}

DateTime _readTime(Map<String, Object?> json, String key, String type) =>
    DateTime.fromMicrosecondsSinceEpoch(readInt(json, key, type));
