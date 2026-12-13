import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/set_cue_reminder.dart';
import 'package:posture_coach/features/home/home_content.dart';

import '../../support/test_content.dart';

const _elbows = 'Wait, one elbow is lower. Keep them level.';
const _reach = 'Slide your arms a little higher, if it feels comfortable.';
const _cues = {'elbows': _elbows, 'reach': _reach, 'same_elbows': _elbows};

ExerciseSummary _summary(List<List<String>> flags, {bool isHold = false}) =>
    ExerciseSummary(
      exerciseId: 'test_exercise',
      isHold: isHold,
      reps: [
        for (final (index, rules) in flags.indexed)
          RepResult(
            number: index + 1,
            completedAt: Duration(seconds: index + 1),
            flaggedRules: rules,
          ),
      ],
      held: isHold ? const Duration(seconds: 10) : Duration.zero,
    );

void main() {
  test(
    'reminders retain comfort wording and handle rules without repeats',
    () async {
      final content = await loadHomeContent(testAssetReader());
      final split = content.exercises.exercises['split_squat']!;
      final depth = split.rules.firstWhere(
        (rule) => rule.cueId == 'lower_further',
      );
      final chest = split.rules.firstWhere(
        (rule) => rule.cueId == 'keep_chest_tall',
      );
      expect(
        focusCueText(split, depth),
        "Back knee lower, if it's comfortable.",
      );
      expect(focusCueText(split, chest), 'Keep your chest tall.');
    },
  );

  test('selects by frequency, skipping unmapped or unflagged reps', () {
    final summary = _summary([
      ['unknown', 'reach'],
      ['unknown', 'reach'],
      ['unknown', 'elbows'],
      ['unknown'],
      [],
    ]);
    expect(nextSetCue(_cues, [(null, summary)]), (
      cue: _reach,
      occurrences: 'On 2 reps (1 and 2)',
    ));
  });

  test('identical cue text counts once per rep and ties use rule order', () {
    final summary = _summary([
      ['reach'],
      ['same_elbows', 'elbows'],
    ]);
    expect(nextSetCue(_cues, [(null, summary)]), (
      cue: _elbows,
      occurrences: 'On 1 rep (2)',
    ));
    expect(
      nextSetCue(
        {'reach': _reach, 'elbows': _elbows, 'same_elbows': _elbows},
        [(null, summary)],
      ),
      (cue: _reach, occurrences: 'On 1 rep (1)'),
    );
  });

  test(
    'coached sides count separately and identify overlapping rep numbers',
    () {
      final left = _summary([
        ['elbows'],
        [],
        ['elbows'],
      ]);
      final right = _summary([
        ['elbows'],
      ]);
      expect(nextSetCue(_cues, [(Side.left, left), (Side.right, right)]), (
        cue: _elbows,
        occurrences: 'On 3 reps (1 and 3 on the left, 1 on the right)',
      ));
      expect(nextSetCue(_cues, [(Side.left, left)]), (
        cue: _elbows,
        occurrences: 'On 2 reps (1 and 3 on the left)',
      ));
    },
  );

  test('holds, zero reps, and sets without mapped flags have no reminder', () {
    for (final summary in [
      _summary([], isHold: true),
      _summary([]),
      _summary([
        [],
        ['unknown'],
      ]),
    ]) {
      expect(nextSetCue(_cues, [(null, summary)]), isNull);
    }
  });
}
