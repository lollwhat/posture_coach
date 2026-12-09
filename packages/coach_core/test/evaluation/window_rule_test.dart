import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';

// Sprint module D7: the wall slide's frame rule read inside labelled time
// windows (pre-registration section 8, module D7 amendment). Hand-made
// front-view frames only; no dataset landmarks are committed (D50(f)).

const _ms = Duration(milliseconds: 1);

/// A front-view frame at [ms] with shoulders 100 px apart (one shoulder
/// width) and the left elbow [d] shoulder widths lower than the right, or
/// no left elbow when [d] is null.
PoseFrame frontFrame(int ms, double? d) => PoseFrame(
  timestamp: _ms * ms,
  imageWidth: 400,
  imageHeight: 400,
  landmarks: {
    Joint.leftShoulder: const Landmark(x: 100, y: 100, z: 0, likelihood: 1),
    Joint.rightShoulder: const Landmark(x: 200, y: 100, z: 0, likelihood: 1),
    Joint.rightElbow: const Landmark(x: 200, y: 200, z: 0, likelihood: 1),
    if (d != null)
      Joint.leftElbow: Landmark(x: 100, y: 200 + 100 * d, z: 0, likelihood: 1),
  },
);

void main() {
  late FormRule rule;
  setUpAll(() async {
    final wallSlide = (await loadShipped()).exercises['wall_slide']!;
    rule = wallSlide.rules.singleWhere((r) => r.id == 'uneven_elbow_height');
  });
  final front = MeasureContext(view: CameraView.front);

  List<double?> peaks(
    List<PoseFrame> frames,
    List<RepWindow> windows, {
    int minMs = 200,
  }) => sustainedPeaks(
    frames: frames,
    measurement: rule.measurement,
    context: front,
    windows: windows,
    minDuration: _ms * minMs,
  );

  RepWindow w(int from, int to) => (start: _ms * from, end: _ms * to);

  test('the shipped rule is the one pre-registered: 0.19 sw, 200 ms', () {
    expect(rule.evaluation, RuleEvaluation.frame);
    expect(rule.comparison, Comparison.greaterThan);
    expect(rule.threshold, 0.19);
    expect(rule.minDuration, _ms * 200);
  });

  test('the measure on the hand-made frames is the elbow difference', () {
    expect(
      rule.measurement.measure(frontFrame(0, 0.3), front),
      closeTo(0.3, 1e-9),
    );
  });

  test('the highest value held for the minimum duration', () {
    // 0.30 for 0–200 ms, then 0.25 to 300 ms: the best 200 ms run is
    // 0–200 at 0.30; 100–300 holds only 0.25.
    final frames = [
      for (var t = 0; t <= 200; t += 50) frontFrame(t, 0.30),
      frontFrame(250, 0.25),
      frontFrame(300, 0.25),
    ];
    final p = peaks(frames, [w(0, 300)]).single!;
    expect(p, closeTo(0.30, 1e-9));
    expect(firesAbove(p, 0.19), isTrue);
  });

  test('a run exactly the minimum duration counts; shorter does not', () {
    final exact = [for (var t = 0; t <= 200; t += 50) frontFrame(t, 0.3)];
    expect(peaks(exact, [w(0, 1000)]).single, closeTo(0.3, 1e-9));
    final short = [for (var t = 0; t <= 150; t += 50) frontFrame(t, 0.3)];
    expect(peaks(short, [w(0, 1000)]).single, isNull);
  });

  test('a frame that cannot be measured breaks the run', () {
    final frames = [
      for (var t = 0; t <= 100; t += 50) frontFrame(t, 0.3),
      frontFrame(150, null),
      for (var t = 200; t <= 300; t += 50) frontFrame(t, 0.3),
    ];
    expect(peaks(frames, [w(0, 300)]).single, isNull);
  });

  test('frames outside the window are not read', () {
    final frames = [
      for (var t = 0; t <= 400; t += 50) frontFrame(t, 0.3),
      for (var t = 450; t <= 900; t += 50) frontFrame(t, 0.05),
    ];
    final p = peaks(frames, [w(0, 400), w(500, 900)]);
    expect(p[0], closeTo(0.3, 1e-9));
    expect(p[1], closeTo(0.05, 1e-9));
    expect(firesAbove(p[1], 0.19), isFalse);
    // A window that starts inside the high stretch reads only its part.
    expect(peaks(frames, [w(300, 900)]).single, closeTo(0.05, 1e-9));
  });

  test('the bound is the lowest value in the shortest qualifying run', () {
    // 0.4, 0.2, 0.4, 0.4, 0.4 at 50 ms steps: runs of 200 ms are 0–200
    // (min 0.2) and 50–250 (min 0.2); 0.4 alone holds only 100–250 (150 ms).
    final frames = [
      frontFrame(0, 0.4),
      frontFrame(50, 0.2),
      frontFrame(100, 0.4),
      frontFrame(150, 0.4),
      frontFrame(200, 0.4),
      frontFrame(250, 0.4),
    ];
    expect(peaks(frames, [w(0, 250)]).single, closeTo(0.2, 1e-9));
  });

  test('firesAbove is strictly above and false with no value', () {
    expect(firesAbove(0.19, 0.19), isFalse);
    expect(firesAbove(0.1901, 0.19), isTrue);
    expect(firesAbove(null, 0.19), isFalse);
  });

  test('a window that ends before it starts is refused', () {
    expect(() => peaks([frontFrame(0, 0.3)], [w(100, 0)]), throwsArgumentError);
  });
}
