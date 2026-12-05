import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/history_screen.dart';

void main() {
  RepResult rep(int n, {bool flagged = false}) => RepResult(
    number: n,
    completedAt: Duration(seconds: n),
    flaggedRules: flagged ? const ['r'] : const [],
  );

  test('set text reports reps, form cues and hold time (FC-7)', () {
    expect(
      setText(
        ExerciseSummary(
          exerciseId: 'x',
          isHold: false,
          reps: [rep(1), rep(2, flagged: true)],
          held: Duration.zero,
        ),
      ),
      '2 reps, 1 with a form cue',
    );
    expect(
      setText(
        ExerciseSummary(
          exerciseId: 'x',
          isHold: false,
          reps: [rep(1)],
          held: Duration.zero,
        ),
      ),
      '1 rep',
    );
    expect(
      setText(
        ExerciseSummary(
          exerciseId: 'x',
          isHold: true,
          reps: const [],
          held: const Duration(seconds: 65),
        ),
      ),
      'held for 1:05',
    );
  });

  test('feel ratings read as the user chose them (D30)', () {
    expect(
      [for (final r in FeelRating.values) feelRatingText(r)],
      ['Too easy', 'About right', 'Too hard'],
    );
  });
}
