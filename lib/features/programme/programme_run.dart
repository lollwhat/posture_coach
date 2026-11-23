import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/history_providers.dart';
import '../intake/intake_controller.dart';

/// Today's workout on the current programme: the sets done so far, and
/// whether saving any of them failed.
final class CurrentSession {
  const CurrentSession({this.session, this.saveFailed = false});

  /// Null until the first set today. Its id is 0 until the session is
  /// stored.
  final SessionRecord? session;

  /// A set could not be stored. It still shows here, but not in history.
  final bool saveFailed;

  /// The sets of each exercise, by exercise id, in order.
  Map<String, List<ExerciseSummary>> get byExercise =>
      session?.setsByExercise ?? const {};
}

/// Records each coached set in session history (HE-1, FC-7). A set joins
/// today's session for the current programme, or starts one; the session
/// is marked completed once every exercise has all its sets.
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

  @override
  CurrentSession build() {
    // A different programme starts a new session.
    final programmeId = ref.watch(
      intakeControllerProvider.select((s) => s.programmeId),
    );
    _queue = Future.value();
    final latest = ref.read(storedAtStartProvider).latestSession;
    if (programmeId != null &&
        continuesSession(
          latest,
          programmeId: programmeId,
          at: ref.read(clockProvider)(),
        )) {
      return CurrentSession(session: latest);
    }
    return const CurrentSession();
  }

  /// Adds one coached set: [summary] of [exerciseName], begun at
  /// [startedAt] and finished now. Returns once it is stored, or failed to
  /// be; the programme screen shows the set at once either way.
  Future<void> record(
    ExerciseSummary summary, {
    required String exerciseName,
    required DateTime startedAt,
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
    return _queue = _queue.then((_) async {
      try {
        await waitForProgramme;
        // Read the id again: an earlier save in the queue may have set it.
        final known = ref.mounted ? state.session : null;
        var id = continues && known != null ? known.id : 0;
        if (id == 0) {
          id = await repository.startSession(
            programmeId: programmeId,
            startedAt: session.startedAt,
          );
          // Before adding the set, so a failed set does not leave the next
          // one to start a second session.
          if (ref.mounted && state.session?.startedAt == session.startedAt) {
            state = CurrentSession(
              session: state.session!.withId(id),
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

  /// The set stays on screen; history lacks it.
  void _saveFailed() {
    if (ref.mounted) {
      state = CurrentSession(session: state.session, saveFailed: true);
    }
  }
}

extension on SessionRecord {
  SessionRecord withId(int id) => SessionRecord(
    id: id,
    programmeId: programmeId,
    startedAt: startedAt,
    completed: completed,
    sets: sets,
  );
}

/// The sets done today on the current programme, by exercise id, each with
/// its summary (FC-7), in the order they were done.
final programmeRunProvider = Provider<Map<String, List<ExerciseSummary>>>(
  (ref) => ref.watch(currentSessionProvider).byExercise,
);
