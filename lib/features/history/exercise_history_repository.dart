import 'dart:convert';

import 'package:coach_core/coach_core.dart';

/// Exercise history (D40, D43(e)): one [ExerciseEntry] per exercise run,
/// with 1 to [SetProgression.maxSets] sets, and each exercise's set level
/// (D30). Providers and the coaching path depend on this interface, never
/// on a concrete store (D24, NF-4).
///
/// An entry is stored only once its first set ends (developer's decision,
/// M6): a run left before any set ends leaves nothing in history, so every
/// stored entry is a valid [ExerciseEntry].
///
/// Delete-all is on `UserDataStore`, which owns this repository (HE-3).
abstract interface class ExerciseHistoryRepository {
  /// Stores a new, unfinished entry holding [firstSet] and returns its id
  /// (above 0). The entry's exercise, name and start time are the set's.
  /// Throws [ArgumentError] if the set's exercise id is empty.
  Future<int> startEntry(CompletedSet firstSet);

  /// Adds [set] after the entry's other sets. Throws [ArgumentError] if the
  /// entry does not exist, is finished, already has
  /// [SetProgression.maxSets] sets, or [set] is of another exercise.
  Future<void> addSet(int entryId, CompletedSet set);

  /// Adds the self-reported [other] side to the entry's last set, a
  /// per-side set stored when its coached side ended (D29). Throws
  /// [ArgumentError] if the entry does not exist, if its last set has no
  /// coached side or [other] is that side, or if it already has its other
  /// side.
  Future<void> addOtherSide(int entryId, SelfReportedSide other);

  /// Marks the run ended at [at]: the entry takes no more sets. Throws
  /// [ArgumentError] if the entry does not exist, is already finished, or
  /// [at] is before its start.
  Future<void> finishEntry(int entryId, DateTime at);

  /// Stores the user's answer to "How did that feel?" (D30), replacing an
  /// earlier one. Allowed before the entry is finished (M3). Throws
  /// [ArgumentError] if the entry does not exist.
  Future<void> rateEntry(int entryId, FeelRating rating);

  /// Every entry, finished or not, newest first (by start time, then id).
  Future<List<ExerciseEntry>> entries();

  /// The latest **finished** entry of [exerciseId] (by finish time, then
  /// id), or null. An unfinished run started after it does not hide it,
  /// so an earned set offer survives an abandoned run (M3, [setsToOffer]).
  Future<ExerciseEntry?> latestFinishedEntry(String exerciseId);

  /// The set level of [exerciseId] (D30): [SetProgression.startingSets]
  /// with no answered offer until [saveSetLevel] stores another.
  Future<SetLevel> setLevel(String exerciseId);

  /// Stores [level] for [exerciseId], replacing any earlier one. Throws
  /// [ArgumentError] if [exerciseId] is empty, or the level names an
  /// answered offer after an entry that is not a stored entry of
  /// [exerciseId].
  Future<void> saveSetLevel(String exerciseId, SetLevel level);
}

/// [ExerciseHistoryRepository] in memory, inside `InMemoryUserDataStore`.
///
/// Sets are kept as JSON text, as the other in-memory records are, so a
/// value that does not survive serialisation fails here too and a caller
/// cannot change a stored record through a reference it still holds.
final class InMemoryExerciseHistory implements ExerciseHistoryRepository {
  final _entries = <int, _StoredEntry>{};
  final _levels = <String, ({int sets, int? answeredAfter})>{};
  var _nextId = 1;

  /// Forgets every entry and set level (HE-3).
  void clear() {
    _entries.clear();
    _levels.clear();
  }

  @override
  Future<int> startEntry(CompletedSet firstSet) async {
    if (firstSet.exerciseId.isEmpty) {
      throw ArgumentError.value(firstSet.exerciseId, 'exerciseId', 'empty');
    }
    final id = _nextId++;
    _entries[id] = _StoredEntry(
      id: id,
      exerciseId: firstSet.exerciseId,
      exerciseName: firstSet.exerciseName,
      startedAtUs: firstSet.startedAt.microsecondsSinceEpoch,
    )..sets.add(jsonEncode(firstSet.toJson()));
    return id;
  }

  @override
  Future<void> addSet(int entryId, CompletedSet set) async {
    final entry = _entry(entryId);
    if (entry.finishedAtUs != null) {
      throw ArgumentError.value(entryId, 'entryId', 'already finished');
    }
    if (entry.sets.length >= SetProgression.maxSets) {
      throw ArgumentError.value(entryId, 'entryId', 'has its maximum sets');
    }
    if (set.exerciseId != entry.exerciseId) {
      throw ArgumentError.value(set.exerciseId, 'set', 'another exercise');
    }
    entry.sets.add(jsonEncode(set.toJson()));
  }

  @override
  Future<void> addOtherSide(int entryId, SelfReportedSide other) async {
    final sets = _entry(entryId).sets;
    final last = CompletedSet.fromJson(
      jsonDecode(sets.last) as Map<String, Object?>,
    );
    if (last.coachedSide == null || last.coachedSide == other.side) {
      throw ArgumentError.value(
        other,
        'other',
        'the last set has no coached side, or it is this one',
      );
    }
    if (last.selfReported != null) {
      throw ArgumentError.value(other, 'other', 'already reported');
    }
    sets.last = jsonEncode(last.withOtherSide(other).toJson());
  }

  @override
  Future<void> finishEntry(int entryId, DateTime at) async {
    final entry = _entry(entryId);
    if (entry.finishedAtUs != null) {
      throw ArgumentError.value(entryId, 'entryId', 'already finished');
    }
    if (at.microsecondsSinceEpoch < entry.startedAtUs) {
      throw ArgumentError.value(at, 'at', 'before the entry started');
    }
    entry.finishedAtUs = at.microsecondsSinceEpoch;
  }

  @override
  Future<void> rateEntry(int entryId, FeelRating rating) async {
    _entry(entryId).feelRating = rating.name;
  }

  _StoredEntry _entry(int id) =>
      _entries[id] ?? (throw ArgumentError.value(id, 'entryId', 'unknown'));

  @override
  Future<List<ExerciseEntry>> entries() async {
    final all = _entries.values.toList()
      ..sort(
        (a, b) => a.startedAtUs != b.startedAtUs
            ? b.startedAtUs.compareTo(a.startedAtUs)
            : b.id.compareTo(a.id),
      );
    return [for (final e in all) e.read()];
  }

  @override
  Future<ExerciseEntry?> latestFinishedEntry(String exerciseId) async {
    final finished =
        _entries.values
            .where((e) => e.exerciseId == exerciseId && e.finishedAtUs != null)
            .toList()
          ..sort(
            (a, b) => a.finishedAtUs != b.finishedAtUs
                ? b.finishedAtUs!.compareTo(a.finishedAtUs!)
                : b.id.compareTo(a.id),
          );
    return finished.firstOrNull?.read();
  }

  @override
  Future<SetLevel> setLevel(String exerciseId) async =>
      switch (_levels[exerciseId]) {
        final l? => SetLevel(sets: l.sets, offerAnsweredAfter: l.answeredAfter),
        null => SetLevel(),
      };

  @override
  Future<void> saveSetLevel(String exerciseId, SetLevel level) async {
    if (exerciseId.isEmpty) {
      throw ArgumentError.value(exerciseId, 'exerciseId', 'empty');
    }
    if (level.offerAnsweredAfter case final id?
        when _entries[id]?.exerciseId != exerciseId) {
      throw ArgumentError.value(
        id,
        'level.offerAnsweredAfter',
        'not a stored entry of $exerciseId',
      );
    }
    _levels[exerciseId] = (
      sets: level.sets,
      answeredAfter: level.offerAnsweredAfter,
    );
  }
}

final class _StoredEntry {
  _StoredEntry({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    required this.startedAtUs,
  });

  final int id;
  final String exerciseId;
  final String exerciseName;
  final int startedAtUs;
  int? finishedAtUs;
  String? feelRating;
  final sets = <String>[];

  ExerciseEntry read() => ExerciseEntry(
    id: id,
    exerciseId: exerciseId,
    exerciseName: exerciseName,
    startedAt: DateTime.fromMicrosecondsSinceEpoch(startedAtUs),
    finishedAt: switch (finishedAtUs) {
      final us? => DateTime.fromMicrosecondsSinceEpoch(us),
      null => null,
    },
    feelRating: switch (feelRating) {
      final name? => FeelRating.fromName(name),
      null => null,
    },
    sets: [
      for (final s in sets)
        CompletedSet.fromJson(jsonDecode(s) as Map<String, Object?>),
    ],
  );
}
