/// D38: every faulty rep is corrected, with no repeat limit (FC-4, FC-5).
/// The shipped split squat cue texts and rules; the frames and the rep
/// completions are SYNTHETIC.
library;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'shipped_exercises.dart';

void main() {
  late ExerciseDefinition squat;
  late FormRule depth;

  setUpAll(() async {
    squat = (await loadShipped()).exercises['split_squat']!;
    depth = squat.rules.singleWhere((r) => r.id == 'partial_depth');
  });

  const full =
      "Wait, that one was shallow. Lower your back knee, if it's "
      'comfortable.';
  const short = "Wait. Back knee lower, if it's comfortable.";
  const fixed = "That's it.";

  /// A side-view frame with the near (left) knee at 90 degrees when [deep],
  /// else straight: either side of the shipped depth threshold.
  PoseFrame leg(int ms, {required bool deep}) {
    Landmark at(double x, double y) => Landmark(x: x, y: y, likelihood: 1);
    return PoseFrame(
      timestamp: Duration(milliseconds: ms),
      imageWidth: 480,
      imageHeight: 640,
      landmarks: {
        Joint.leftHip: at(200, 300),
        Joint.leftKnee: at(200, 400),
        Joint.leftAnkle: deep ? at(300, 400) : at(200, 500),
      },
    );
  }

  /// Feeds one rep per entry of [deep] and returns what was said on each, an
  /// empty string for a silent rep.
  List<String> reps(List<bool> deep) {
    final evaluator = FormRuleEvaluator(
      rules: squat.rules,
      cueTexts: squat.cues,
      context: MeasureContext(view: squat.cameraView, nearSide: Side.left),
      mode: CueMode.perRep,
    );
    expect(evaluator.rules, [depth]);
    var t = 0;
    return [
      for (final d in deep)
        [
          for (final (phase, done) in [
            (MovementPhase.bottom, false),
            (MovementPhase.top, true),
          ])
            ?evaluator
                .update(
                  at: Duration(milliseconds: t += 40),
                  frame: leg(t, deep: d),
                  phase: phase,
                  repCompleted: done,
                )
                .cue
                ?.text,
        ].join(' + '),
    ];
  }

  test('a long run of shallow reps corrects every one: the full form, then '
      'the short form each time (D38)', () {
    expect(reps(List.filled(30, false)), [full, ...List.filled(29, short)]);
  });

  test('a fault that goes away is confirmed once, and gets the full form '
      'again when it returns, however long it ran before (D34, D38)', () {
    const shallow = false, deep = true;
    expect(
      reps([
        ...List.filled(5, shallow),
        deep,
        deep,
        ...List.filled(5, shallow),
        deep,
        shallow,
      ]),
      [
        full,
        ...List.filled(4, short),
        fixed,
        '',
        full,
        ...List.filled(4, short),
        fixed,
        full,
      ],
    );
  });
}
