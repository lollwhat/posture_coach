import 'dart:convert';

import 'package:coach_core/coach_core.dart';

import '../onboarding/settings_repository.dart';

/// Stored programmes, each with the intake it came from (spec section 8).
/// Providers depend on this interface, never on a concrete store (D24).
abstract interface class ProgrammeRepository {
  /// Stores [programme]. Throws [ArgumentError] if its id is already
  /// stored.
  Future<void> saveProgramme(SavedProgramme programme);

  /// The most recently created programme, or null if none is stored. Its
  /// intake is the one that drives the app.
  Future<SavedProgramme?> latestProgramme();

  /// The programme with [id], or null.
  Future<SavedProgramme?> programme(String id);

  /// The set level of programme [programmeId] (D30): 1 set with no
  /// answered offer until [saveSetLevel] stores another.
  Future<SetLevel> setLevel(String programmeId);

  /// Stores [level] for programme [programmeId], replacing any earlier one
  /// (D30, RE-6). Throws [ArgumentError] if the programme is not stored.
  Future<void> saveSetLevel(String programmeId, SetLevel level);
}

/// Workout history (HE-1): sessions, their sets, each rep's form flags.
abstract interface class SessionRepository {
  /// Starts a session for a stored programme and returns its id. Throws
  /// [ArgumentError] if [programmeId] is not stored.
  Future<int> startSession({
    required String programmeId,
    required DateTime startedAt,
  });

  /// Adds [set] after the session's other sets. Throws [ArgumentError] if
  /// the session does not exist.
  Future<void> addSet(int sessionId, CompletedSet set);

  /// Adds the self-reported [other] side to the session's last set, a
  /// per-side set stored when its coached side ended (D29). Throws
  /// [ArgumentError] if the session does not exist or has no sets, if the
  /// last set has no coached side or [other] is that side, or if it already
  /// has its other side.
  Future<void> addOtherSide(int sessionId, SelfReportedSide other);

  /// Marks the session completed. Throws [ArgumentError] if it does not
  /// exist.
  Future<void> markCompleted(int sessionId);

  /// Records that the user finished the session at [at] (D28): it takes no
  /// more sets. Throws [ArgumentError] if it does not exist.
  Future<void> finishSession(int sessionId, DateTime at);

  /// Stores the user's answer to "How did that feel?" for the session
  /// (D30), replacing an earlier answer. Throws [ArgumentError] if it does
  /// not exist.
  Future<void> rateSession(int sessionId, FeelRating rating);

  /// Every session, newest first (by start time, then by id).
  Future<List<SessionRecord>> sessions();

  /// The newest session, or null.
  Future<SessionRecord?> latestSession();
}

/// Posture checks (HE-5, D31): the averaged values only, never images or
/// landmarks (NF-4).
abstract interface class PostureCheckRepository {
  /// Stores [check] after the others.
  Future<void> savePostureCheck(SavedPostureCheck check);

  /// Every stored check, oldest first (by time, then by save order).
  Future<List<SavedPostureCheck>> postureChecks();
}

/// Everything the app stores about the user apart from settings, in one
/// place, so it can all be deleted at once (HE-3, NF-5).
abstract interface class UserDataStore
    implements ProgrammeRepository, SessionRepository, PostureCheckRepository {
  /// Deletes every programme, intake, set level, session (with its feel
  /// rating) and posture check, leaving nothing to read back.
  Future<void> deleteAll();
}

/// Keeps everything in memory. Used in tests, and as the fallback when
/// the device database cannot be opened (then nothing outlives the app).
///
/// Records are kept as JSON text, as the database keeps them, so a value
/// that does not survive serialisation fails here too, and callers can
/// never change a stored record through a reference they still hold.
final class InMemoryUserDataStore implements UserDataStore {
  /// [alsoDelete] runs on [deleteAll]: as the fallback, it deletes the
  /// database file that could not be opened, so delete-all still leaves
  /// nothing behind on the device (HE-3).
  InMemoryUserDataStore({this._alsoDelete});

  final Future<void> Function()? _alsoDelete;
  final _programmes = <String, _StoredProgramme>{};
  final _setLevels = <String, ({int sets, int? answeredAfter})>{};
  final _sessions = <int, _StoredSession>{};
  var _nextSessionId = 1;
  final _postureChecks = <String>[];

  @override
  Future<void> savePostureCheck(SavedPostureCheck check) async {
    _postureChecks.add(jsonEncode(check.toJson()));
  }

  @override
  Future<List<SavedPostureCheck>> postureChecks() async {
    final all =
        [
          for (final (i, s) in _postureChecks.indexed)
            (
              i,
              SavedPostureCheck.fromJson(jsonDecode(s) as Map<String, Object?>),
            ),
        ]..sort(
          (a, b) => a.$2.checkedAt != b.$2.checkedAt
              ? a.$2.checkedAt.compareTo(b.$2.checkedAt)
              : a.$1.compareTo(b.$1),
        );
    return [for (final (_, c) in all) c];
  }

  @override
  Future<void> saveProgramme(SavedProgramme programme) async {
    if (_programmes.containsKey(programme.id)) {
      throw ArgumentError.value(programme.id, 'id', 'already stored');
    }
    _programmes[programme.id] = _StoredProgramme(
      id: programme.id,
      createdAtUs: programme.createdAt.microsecondsSinceEpoch,
      order: _programmes.length,
      intake: jsonEncode(programme.intake.toJson()),
      programme: jsonEncode(programme.programme.toJson()),
    );
  }

  @override
  Future<SavedProgramme?> latestProgramme() async {
    final all = _programmes.values.toList()
      ..sort(
        (a, b) => a.createdAtUs != b.createdAtUs
            ? b.createdAtUs.compareTo(a.createdAtUs)
            : b.order.compareTo(a.order),
      );
    return all.isEmpty ? null : all.first.read();
  }

  @override
  Future<SavedProgramme?> programme(String id) async => _programmes[id]?.read();

  @override
  Future<SetLevel> setLevel(String programmeId) async =>
      switch (_setLevels[programmeId]) {
        final l? => SetLevel(sets: l.sets, offerAnsweredAfter: l.answeredAfter),
        null => SetLevel(),
      };

  @override
  Future<void> saveSetLevel(String programmeId, SetLevel level) async {
    if (!_programmes.containsKey(programmeId)) {
      throw ArgumentError.value(programmeId, 'programmeId', 'not stored');
    }
    _setLevels[programmeId] = (
      sets: level.sets,
      answeredAfter: level.offerAnsweredAfter,
    );
  }

  @override
  Future<int> startSession({
    required String programmeId,
    required DateTime startedAt,
  }) async {
    if (!_programmes.containsKey(programmeId)) {
      throw ArgumentError.value(programmeId, 'programmeId', 'not stored');
    }
    final id = _nextSessionId++;
    _sessions[id] = _StoredSession(
      id: id,
      programmeId: programmeId,
      startedAtUs: startedAt.microsecondsSinceEpoch,
    );
    return id;
  }

  @override
  Future<void> addSet(int sessionId, CompletedSet set) async {
    _session(sessionId).sets.add(jsonEncode(set.toJson()));
  }

  @override
  Future<void> addOtherSide(int sessionId, SelfReportedSide other) async {
    final sets = _session(sessionId).sets;
    if (sets.isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'no set to add to');
    }
    final last = CompletedSet.fromJson(
      jsonDecode(sets.last) as Map<String, Object?>,
    );
    if (last.coachedSide == null) {
      throw ArgumentError.value(
        other,
        'other',
        'the last set has no coached side',
      );
    }
    if (last.selfReported != null) {
      throw ArgumentError.value(other, 'other', 'already reported');
    }
    // Throws ArgumentError if [other] is the coached side.
    sets.last = jsonEncode(last.withOtherSide(other).toJson());
  }

  @override
  Future<void> markCompleted(int sessionId) async {
    _session(sessionId).completed = true;
  }

  @override
  Future<void> finishSession(int sessionId, DateTime at) async {
    _session(sessionId).finishedAtUs = at.microsecondsSinceEpoch;
  }

  @override
  Future<void> rateSession(int sessionId, FeelRating rating) async {
    _session(sessionId).feelRating = rating.name;
  }

  _StoredSession _session(int id) =>
      _sessions[id] ?? (throw ArgumentError.value(id, 'sessionId', 'unknown'));

  @override
  Future<List<SessionRecord>> sessions() async {
    final all = _sessions.values.toList()
      ..sort(
        (a, b) => a.startedAtUs != b.startedAtUs
            ? b.startedAtUs.compareTo(a.startedAtUs)
            : b.id.compareTo(a.id),
      );
    return [for (final s in all) s.read()];
  }

  @override
  Future<SessionRecord?> latestSession() async =>
      (await sessions()).firstOrNull;

  @override
  Future<void> deleteAll() async {
    await _alsoDelete?.call();
    _programmes.clear();
    _setLevels.clear();
    _sessions.clear();
    _postureChecks.clear();
  }
}

final class _StoredProgramme {
  _StoredProgramme({
    required this.id,
    required this.createdAtUs,
    required this.order,
    required this.intake,
    required this.programme,
  });

  final String id;
  final int createdAtUs;
  final int order;
  final String intake;
  final String programme;

  SavedProgramme read() => SavedProgramme(
    id: id,
    createdAt: DateTime.fromMicrosecondsSinceEpoch(createdAtUs),
    intake: IntakeResponse.fromJson(jsonDecode(intake) as Map<String, Object?>),
    programme: Programme.fromJson(
      jsonDecode(programme) as Map<String, Object?>,
    ),
  );
}

final class _StoredSession {
  _StoredSession({
    required this.id,
    required this.programmeId,
    required this.startedAtUs,
  });

  final int id;
  final String programmeId;
  final int startedAtUs;
  var completed = false;
  int? finishedAtUs;
  String? feelRating;
  final sets = <String>[];

  SessionRecord read() => SessionRecord(
    id: id,
    programmeId: programmeId,
    startedAt: DateTime.fromMicrosecondsSinceEpoch(startedAtUs),
    completed: completed,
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

/// Deletes everything the app stored about the user (HE-3, NF-5):
/// programmes, intakes, set levels, sessions with their feel ratings
/// (D30) and posture checks (HE-5) in [store], and every setting,
/// including onboarding acceptance, in [settings].
///
/// Developer fixture recordings (build-flag recording mode only) are not
/// user data and are not touched (spec 8.1).
Future<void> deleteAllUserData(
  UserDataStore store,
  SettingsRepository settings,
) async {
  await store.deleteAll();
  await settings.clear();
}
