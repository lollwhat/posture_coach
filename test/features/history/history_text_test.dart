import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/history/history_screen.dart';

void main() {
  RepResult rep(int n, {bool flagged = false}) => RepResult(
    number: n,
    completedAt: Duration(seconds: n),
    flaggedRules: flagged ? const ['r'] : const [],
  );

  test('set text reports reps or hold time; form cues are left to the rep '
      'row (FC-7, D44)', () {
    expect(
      setText(
        ExerciseSummary(
          exerciseId: 'x',
          isHold: false,
          reps: [rep(1), rep(2, flagged: true)],
          held: Duration.zero,
        ),
      ),
      '2 reps',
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

  test('the chart text says "no reps counted" for an entry with no reps, '
      'never "0 of 0" (M10)', () {
    final text = chartSemantics([
      HistoryChartPoint(
        entryId: 1,
        startedAt: DateTime(2026, 11, 20, 9),
        withoutCue: 0,
        total: 0,
        finished: true,
      ),
    ]);
    expect(text, 'Last run. Fri 20 Nov 2026, 09:00: no reps counted.');
  });
}
