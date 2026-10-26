import 'package:coach_core/coach_core.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/pose_spike/skeleton_painter.dart';

void main() {
  const l = Landmark(x: 120, y: 160, likelihood: 1);

  test('scales upright image pixels to the preview box', () {
    expect(
      toPreview(
        l,
        imageWidth: 480,
        imageHeight: 640,
        box: const Size(360, 480),
        mirrorDisplay: false,
      ),
      const Offset(90, 120),
    );
  });

  test('mirrored display flips x only', () {
    expect(
      toPreview(
        l,
        imageWidth: 480,
        imageHeight: 640,
        box: const Size(360, 480),
        mirrorDisplay: true,
      ),
      const Offset(270, 120),
    );
  });
}
