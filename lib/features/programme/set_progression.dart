import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/history_providers.dart';
import '../intake/intake_controller.dart';
import '../intake/programme_content.dart';
import 'programme_run.dart';

/// The answers to "How did that feel?" as the summary and history show
/// them (D30).
String feelRatingText(FeelRating rating) => switch (rating) {
  FeelRating.tooEasy => 'Too easy',
  FeelRating.aboutRight => 'About right',
  FeelRating.tooHard => 'Too hard',
};

/// The reason added to each exercise whose sets went up (RE-2).
String moreSetsReason(int sets) =>
    'Because you said a recent session was not too hard, and you chose '
    '$sets sets.';

/// The set level of the current programme (D30, RE-6): 1 set until the
/// user accepts an offer. A new programme starts at 1 set again.
final setLevelProvider = NotifierProvider<SetLevelNotifier, SetLevel>(
  SetLevelNotifier.new,
);

class SetLevelNotifier extends Notifier<SetLevel> {
  @override
  SetLevel build() {
    final programmeId = ref.watch(
      intakeControllerProvider.select((s) => s.programmeId),
    );
    final stored = ref.read(storedAtStartProvider);
    if (programmeId != null && stored.programme?.id == programmeId) {
      return stored.setLevel ?? SetLevel();
    }
    return SetLevel();
  }

  /// Accepts or declines [offer], the current [setOfferProvider] offer
  /// (D30), and stores the result. If storing fails, the answer still holds
  /// until the app closes.
  Future<void> answer(SetOffer offer, {required bool accepted}) async {
    final programmeId = ref.read(intakeControllerProvider).programmeId;
    if (programmeId == null) return;
    final level = sessionAnswerOffer(
      state,
      sessionId: offer.afterSession,
      offered: offer.sets,
      accepted: accepted,
    );
    state = level;
    final repository = ref.read(programmeRepositoryProvider);
    try {
      await ref.read(intakeControllerProvider.notifier).saving;
      await repository.saveSetLevel(programmeId, level);
    } on Exception {
      // Kept in memory for this run only.
    } on ArgumentError {
      // The programme itself could not be stored.
    }
  }
}

/// An offer of more sets for the next session (D30).
final class SetOffer {
  const SetOffer({required this.sets, required this.afterSession});

  /// Sets of each exercise offered.
  final int sets;

  /// The rated session the offer follows.
  final int afterSession;
}

/// The offer to show before the next session, or null (D30, RE-6). The
/// rule is [sessionSetsToOffer] in coach_core; this only gathers its inputs: the
/// newest session (today's open or finished one, else the newest stored at
/// start-up), the set level, and whether more sets fit the session time.
final setOfferProvider = Provider<SetOffer?>((ref) {
  final intake = ref.watch(intakeControllerProvider);
  final programme = intake.programme;
  final programmeId = intake.programmeId;
  if (programme == null || programmeId == null) return null;
  final current = ref.watch(currentSessionProvider);
  final last =
      current.session ??
      current.finished ??
      ref.watch(storedAtStartProvider.select((s) => s.latestSession));
  final gate = ref.watch(contentGateProvider).value;
  final sets = sessionSetsToOffer(
    programmeId: programmeId,
    level: ref.watch(setLevelProvider),
    lastSession: last,
    fits: (n) =>
        gate is ContentReady &&
        gate.engine.withSetsPerExercise(programme, n) != null,
  );
  return sets == null ? null : SetOffer(sets: sets, afterSession: last!.id);
});

/// The programme as the user does it now: the generated programme at the
/// current set level (D30), within the session time (RE-4). Null without a
/// programme.
final activeProgrammeProvider = Provider<Programme?>((ref) {
  final programme = ref.watch(
    intakeControllerProvider.select((s) => s.programme),
  );
  if (programme == null) return null;
  final sets = ref.watch(setLevelProvider.select((l) => l.sets));
  if (sets <= SetProgression.startingSets) return programme;
  final gate = ref.watch(contentGateProvider).value;
  if (gate is! ContentReady) return programme;
  return gate.engine.withSetsPerExercise(
        programme,
        sets,
        reason: moreSetsReason(sets),
      ) ??
      programme;
});
