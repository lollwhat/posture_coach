import 'package:coach_core/coach_core.dart';

import '../history/history_text.dart';

/// "1 set of 10 reps", "2 sets of 10 reps on each side" or "1 set: hold for
/// 20 seconds". [sets] is the catalogue's default (D52).
String dosageText(Dosage dosage, {required int sets}) {
  final setsText = '$sets ${sets == 1 ? 'set' : 'sets'}';
  final side = dosage.perSide ? ' on each side' : '';
  return switch (dosage) {
    Dosage(:final reps?) =>
      '$setsText of $reps ${reps == 1 ? 'rep' : 'reps'}'
          '$side',
    Dosage(:final holdSeconds) =>
      '$setsText: hold for $holdSeconds seconds$side',
  };
}

/// The camera view the exercise needs (PP-1): "Front view" or "Side view".
String cameraViewText(CameraView view) => switch (view) {
  CameraView.front => 'Front view',
  CameraView.side => 'Side view',
};

/// "1 exercise" or "2 exercises".
String exerciseCountText(int n) => '$n ${n == 1 ? 'exercise' : 'exercises'}';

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
