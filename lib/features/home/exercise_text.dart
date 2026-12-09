import 'package:coach_core/coach_core.dart';

import '../history/history_text.dart';

/// The camera view the exercise needs (PP-1): "Front view" or "Side view".
String cameraViewText(CameraView view) => switch (view) {
  CameraView.front => 'Front view',
  CameraView.side => 'Side view',
};

/// The "Last time" line on an exercise card (HO-1): "Last time: 6 Dec · 9 of
/// 10 reps without a form cue", or "Not done yet" when [last] is null.
/// Counts only, never a grade (NF-6, D44). With [spoken], a comma replaces
/// the dot between date and counts, which a screen reader would read out.
String lastTimeText(LastTime? last, {bool spoken = false}) {
  if (last == null) return 'Not done yet';
  final divider = spoken ? ',' : ' ·';
  return 'Last time: ${shortDateText(last.startedAt)}$divider '
      '${repsWithoutCueText(last.withoutCue, last.total)}';
}
