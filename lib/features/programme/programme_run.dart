import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../intake/intake_controller.dart';

/// The sets coached in this run of the app, by exercise id, each with its
/// summary (FC-7), in the order they were done. In memory only: it is gone
/// when the app closes. Session history (HE-1) replaces this.
final programmeRunProvider =
    NotifierProvider<ProgrammeRun, Map<String, List<ExerciseSummary>>>(
      ProgrammeRun.new,
    );

class ProgrammeRun extends Notifier<Map<String, List<ExerciseSummary>>> {
  @override
  Map<String, List<ExerciseSummary>> build() {
    // A different programme starts a new run.
    ref.watch(intakeControllerProvider.select((s) => s.programme));
    return const {};
  }

  /// Adds one coached set of [summary]'s exercise.
  void record(ExerciseSummary summary) => state = Map.unmodifiable({
    ...state,
    summary.exerciseId: List<ExerciseSummary>.unmodifiable([
      ...?state[summary.exerciseId],
      summary,
    ]),
  });
}
