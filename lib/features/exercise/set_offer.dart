import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/history_providers.dart';

/// The stored set level of an exercise (D30, RE-6): 1 set until the user
/// accepts an offer.
final exerciseSetLevelProvider = FutureProvider.family<SetLevel, String>(
  (ref, exerciseId) =>
      ref.watch(exerciseHistoryRepositoryProvider).setLevel(exerciseId),
);

/// An offer of more sets for the next run of an exercise (D30).
final class ExerciseSetOffer {
  const ExerciseSetOffer({
    required this.sets,
    required this.after,
    required this.level,
  });

  /// Sets offered.
  final int sets;

  /// The finished, rated entry the offer follows.
  final ExerciseEntry after;

  /// The set level the offer was made at.
  final SetLevel level;
}

/// The offer to show on the exercise screen, or null (D30, RE-6). The rule
/// is [setsToOffer] in coach_core; this only gathers its inputs: the set
/// level and the exercise's latest finished entry.
///
/// Whoever finishes or rates an entry, or deletes the data, invalidates
/// this provider.
final exerciseSetOfferProvider =
    FutureProvider.family<ExerciseSetOffer?, String>((ref, exerciseId) async {
      final repository = ref.watch(exerciseHistoryRepositoryProvider);
      final level = await ref.watch(
        exerciseSetLevelProvider(exerciseId).future,
      );
      final last = await repository.latestFinishedEntry(exerciseId);
      final sets = setsToOffer(
        exerciseId: exerciseId,
        level: level,
        lastEntry: last,
      );
      if (sets == null || last == null) return null;
      return ExerciseSetOffer(sets: sets, after: last, level: level);
    });

/// Accepts or declines [offer] for [exerciseId] and stores the new set
/// level ([answerOffer]). Throws if it cannot be stored; the offer then
/// stays, so the user can answer again.
final answerSetOfferProvider =
    Provider<
      Future<void> Function(
        String exerciseId,
        ExerciseSetOffer offer, {
        required bool accepted,
      })
    >(
      (ref) => (exerciseId, offer, {required accepted}) async {
        final level = answerOffer(
          offer.level,
          entryId: offer.after.id,
          offered: offer.sets,
          accepted: accepted,
        );
        await ref
            .read(exerciseHistoryRepositoryProvider)
            .saveSetLevel(exerciseId, level);
        ref.invalidate(exerciseSetLevelProvider(exerciseId));
      },
    );
