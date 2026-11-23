import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/history_providers.dart';
import '../intake/intake_controller.dart';

/// Today's workout on the current programme: the sets done so far, and
/// whether saving any of them failed.
final class CurrentSession {
  const CurrentSession({this.session, this.saveFailed = false, this.finished});

  /// Null until the first set today, and again after Finish session. Its id
  /// is 0 until the session is stored.
  final SessionRecord? session;

  /// A set could not be stored. It still shows here, but not in history.
  final bool saveFailed;

  /// Today's session on this programme that the user finished (D28), until
  /// the next set starts a new one. The programme screen says it is done.
  final SessionRecord? finished;

  /// The sets of the open session, in the order they were done.
  List<CompletedSet> get sets => session?.sets ?? const [];

  /// The sets of each exercise, by exercise id, in order.
  Map<String, List<CompletedSet>> get byExercise {
    final out = <String, List<CompletedSet>>{};
    for (final s in sets) {
      (out[s.exerciseId] ??= []).add(s);
    }
    return out;
  }
}

/// Records each coached set in session history (HE-1, FC-7). A set joins
/// today's open session for the current programme, or starts one; the
/// session is marked completed once every exercise has all its sets, and
/// ends when the user taps Finish session (D28).
///
/// Survives a restart: at start-up the newest stored session is picked up
/// again if it is today's and for the same programme.
final currentSessionProvider =
    NotifierProvider<CurrentSessionNotifier, CurrentSession>(
      CurrentSessionNotifier.new,
    );

class CurrentSessionNotifier extends Notifier<CurrentSession> {
  /// Saves run one after another, in the order the sets were done.
  Future<void> _queue = Future.value();

  /// The stored session the queue last wrote to, by start time. Read only
  /// inside the queue, where earlier saves have already set it.
  ({DateTime startedAt, int id})? _stored;

  /// Bumped on every [build]: jobs still running on an older queue (from a
  /// previous programme) must not write [_stored] for the new one.
  int _generation = 0;

  void _setStored(int generation, DateTime startedAt, int id) {
    if (generation == _generation) _stored = (startedAt: startedAt, id: id);
  }

  @override
  CurrentSession build() {
    // A different programme starts a new session.
    final programmeId = ref.watch(
      intakeControllerProvider.select((s) => s.programmeId),
    );
    _queue = Future.value();
    _stored = null;
    _generation++;
    final latest = ref.read(storedAtStartProvider).latestSession;
    final now = ref.read(clockProvider)();
    if (programmeId != null &&
        continuesSession(latest, programmeId: programmeId, at: now)) {
      _stored = (startedAt: latest!.startedAt, id: latest.id);
      return CurrentSession(session: latest);
    }
    // Finished earlier today on this programme: say so after a restart.
    if (latest != null &&
        latest.finishedAt != null &&
        latest.programmeId == programmeId &&
        _sameDay(latest.startedAt, now)) {
      return CurrentSession(finished: latest);
    }
    return const CurrentSession();
  }

  /// Adds one coached set: [summary] of [exerciseName], begun at
  /// [startedAt] and finished now, with the self-reported [otherSide] of a
  /// per-side exercise (D29). Returns once it is stored, or failed to
  /// be; the programme screen shows the set at once either way.
  Future<void> record(
    ExerciseSummary summary, {
    required String exerciseName,
    required DateTime startedAt,
    SelfReportedSide? otherSide,
  }) {
    final intake = ref.read(intakeControllerProvider);
    final programme = intake.programme;
    final programmeId = intake.programmeId;
    if (programme == null || programmeId == null) return Future.value();

    final set = CompletedSet.of(
      summary,
      exerciseName: exerciseName,
      startedAt: startedAt,
      finishedAt: ref.read(clockProvider)(),
      selfReported: otherSide,
    );
    final current = state.session;
    final continues = continuesSession(
      current,
      programmeId: programmeId,
      at: set.finishedAt,
    );
    final sets = [if (continues) ...current!.sets, set];
    final completed = coversProgramme(programme, sets);
    final session = SessionRecord(
      id: continues ? current!.id : 0,
      programmeId: programmeId,
      startedAt: continues ? current!.startedAt : set.startedAt,
      completed: completed,
      sets: sets,
    );
    state = CurrentSession(session: session, saveFailed: state.saveFailed);

    final wasCompleted = continues && current!.completed;
    final waitForProgramme = ref.read(intakeControllerProvider.notifier).saving;
    final repository = ref.read(sessionRepositoryProvider);
    final generation = _generation;
    return _queue = _queue.then((_) async {
      try {
        await waitForProgramme;
        // An earlier save in the queue may have stored this session.
        final known = _stored;
        var id = continues && known?.startedAt == session.startedAt
            ? known!.id
            : 0;
        if (id == 0) {
          id = await repository.startSession(
            programmeId: programmeId,
            startedAt: session.startedAt,
          );
          // Before adding the set, so a failed set does not leave the next
          // one to start a second session.
          _setStored(generation, session.startedAt, id);
          if (ref.mounted && state.session?.startedAt == session.startedAt) {
            state = CurrentSession(
              session: state.session!.copyWith(id: id),
              saveFailed: state.saveFailed,
            );
          }
        }
        await repository.addSet(id, set);
        if (completed && !wasCompleted) await repository.markCompleted(id);
      } on Exception {
        _saveFailed();
      } on ArgumentError {
        // The programme could not be stored, so the session cannot refer
        // to it. Other errors are bugs and are not hidden.
        _saveFailed();
      }
      if (ref.mounted) ref.invalidate(historyProvider);
    });
  }

  /// Ends today's session (D28): it is stored as finished and takes no
  /// more sets, so the next set starts a new session. Returns the finished
  /// session for the summary, or null when no set was done. The programme
  /// screen shows no sets afterwards.
  SessionRecord? finish() {
    final session = state.session;
    if (session == null || session.sets.isEmpty) return null;
    final finished = session.copyWith(finishedAt: ref.read(clockProvider)());
    state = CurrentSession(saveFailed: state.saveFailed, finished: finished);
    final repository = ref.read(sessionRepositoryProvider);
    _queue = _queue.then((_) async {
      final known = _stored;
      // Never stored: its sets already failed to save, and the programme
      // screen says so.
      if (known == null || known.startedAt != finished.startedAt) return;
      try {
        await repository.finishSession(known.id, finished.finishedAt!);
      } on Exception {
        _saveFailed();
      }
      if (ref.mounted) ref.invalidate(historyProvider);
    });
    return finished;
  }

  /// The set stays on screen; history lacks it.
  void _saveFailed() {
    if (ref.mounted) {
      state = CurrentSession(
        session: state.session,
        saveFailed: true,
        finished: state.finished,
      );
    }
  }
}

bool _sameDay(DateTime a, DateTime b) {
  final x = a.toLocal();
  final y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

/// The sets of today's open session, by exercise id, in the order they
/// were done (FC-7).
final programmeRunProvider = Provider<Map<String, List<CompletedSet>>>(
  (ref) => ref.watch(currentSessionProvider).byExercise,
);

/// The programme screen's main action (D28): the next set, the next
/// exercise, or Finish session once every exercise has its sets. Null
/// without a programme or for one with no exercises.
final nextStepProvider = Provider<NextStep?>((ref) {
  final programme = ref.watch(
    intakeControllerProvider.select((s) => s.programme),
  );
  if (programme == null) return null;
  return nextStep(programme, ref.watch(currentSessionProvider).sets);
});
