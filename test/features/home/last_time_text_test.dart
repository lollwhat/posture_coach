import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/home/exercise_text.dart';

/// The home "Last time" line (HO-1): counts only, never a grade (NF-6, D44).
void main() {
  LastTime last(int withoutCue, int total, {DateTime? at}) => LastTime(
    startedAt: at ?? DateTime(2026, 12, 6, 9),
    withoutCue: withoutCue,
    total: total,
  );

  test('date and reps without a form cue (developer\'s wording, 7 Dec)', () {
    expect(
      lastTimeText(last(9, 10)),
      'Last time: 6 Dec · 9 of 10 reps without a form cue',
    );
  });

  test('one rep is singular; all reps cue-free still reads as a count', () {
    expect(
      lastTimeText(last(1, 1)),
      'Last time: 6 Dec · 1 of 1 rep without a form cue',
    );
    expect(
      lastTimeText(last(10, 10)),
      'Last time: 6 Dec · 10 of 10 reps without a form cue',
    );
    expect(
      lastTimeText(last(0, 4)),
      'Last time: 6 Dec · 0 of 4 reps without a form cue',
    );
  });

  test('no coached reps (a hold, or a run left at once) says so', () {
    expect(lastTimeText(last(0, 0)), 'Last time: 6 Dec · no reps counted');
  });

  test('never done', () {
    expect(lastTimeText(null), 'Not done yet');
    expect(lastTimeText(null, spoken: true), 'Not done yet');
  });

  test('spoken form has a comma in place of the dot', () {
    expect(
      lastTimeText(last(9, 10), spoken: true),
      'Last time: 6 Dec, 9 of 10 reps without a form cue',
    );
  });

  test('the date is local, with no weekday or year', () {
    final utc = DateTime.utc(2026, 1, 31, 12);
    expect(
      lastTimeText(last(1, 2, at: utc)),
      'Last time: ${utc.toLocal().day} Jan · 1 of 2 reps without a form '
      'cue',
    );
  });

  test('no grading words (NF-6)', () {
    final text = lastTimeText(last(0, 10)).toLowerCase();
    for (final word in ['good', 'bad', 'poor', 'perfect', 'wrong', 'score']) {
      expect(text, isNot(contains(word)), reason: word);
    }
  });
}
