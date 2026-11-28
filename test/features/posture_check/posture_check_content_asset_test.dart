/// The shipped posture check content (HE-5, D31, RE-3).
library;

import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/posture_check/posture_check_controller.dart';

void main() {
  final content = PostureCheckContent.parse(
    File(postureCheckAsset).readAsStringSync(),
  );

  test('the trend ships switched off: the O6 multi-day run has not passed '
      '(D31)', () {
    // Turn this on only with the O6 result in docs/spikes, and put its
    // MDC95 in trend.noiseDegrees.
    expect(content.trendEnabled, isFalse);
    expect(content.trendNoiseDegrees, isNull);
  });

  test('the setup states the spike set-up (camera at the top, chest '
      'height, about 2.5 m, side-on, clothing, step out)', () {
    final text = content.stepsFor('left').join(' ');
    for (final phrase in [
      'camera at the top',
      'chest height',
      'about 2.5 m',
      'left side towards the phone',
      'same clothing',
      'step out of the picture',
      '3 captures of 3 seconds',
    ]) {
      expect(text, contains(phrase), reason: phrase);
    }
    expect(text, isNot(contains(PostureCheckContent.sidePlaceholder)));
  });
}
