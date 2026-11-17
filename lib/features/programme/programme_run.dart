import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../intake/intake_controller.dart';

/// The exercises coached in this run of the app, by exercise id, with the
/// latest summary of each (FC-7). In memory only: it is gone when the app
/// closes. Session history (HE-1) replaces this.
final programmeRunProvider =
    NotifierProvider<ProgrammeRun, Map<String, ExerciseSummary>>(
      ProgrammeRun.new,
    );

class ProgrammeRun extends Notifier<Map<String, ExerciseSummary>> {
  @override
  Map<String, ExerciseSummary> build() {
    // A different programme starts a new run.
    ref.watch(intakeControllerProvider.select((s) => s.programme));
    return const {};
  }

  /// Marks [summary]'s exercise done; doing it again replaces the summary.
  void record(ExerciseSummary summary) =>
      state = Map.unmodifiable({...state, summary.exerciseId: summary});
}
