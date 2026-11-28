import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

Map<String, Object?> content({Map<String, Object?>? trend}) => {
  'version': 'posture-check-test',
  'setupSteps': ['Stand with your {side} side towards the phone.', 'Hold.'],
  'explanation': 'These are camera estimates.',
  'trend': trend ?? {'enabled': false, 'noiseDegrees': null},
};

PostureCheckContent parse(Map<String, Object?> json) =>
    PostureCheckContent.parse(jsonEncode(json));

void main() {
  test('parses steps, explanation and a disabled trend', () {
    final c = parse(content());
    expect(c.version, 'posture-check-test');
    expect(c.trendEnabled, isFalse);
    expect(c.trendNoiseDegrees, isNull);
    expect(
      c.stepsFor('left').first,
      'Stand with your left side towards the '
      'phone.',
    );
  });

  test('the trend can be enabled only with an O6 MDC (D31)', () {
    expect(
      () => parse(content(trend: {'enabled': true, 'noiseDegrees': null})),
      throwsFormatException,
    );
    expect(
      () => parse(content(trend: {'enabled': true})),
      throwsFormatException,
    );
    expect(
      () => parse(content(trend: {'enabled': true, 'noiseDegrees': 0})),
      throwsFormatException,
    );
    // Above the 3.38 degree pass mark O6 is partial: snapshot only.
    expect(
      () => parse(content(trend: {'enabled': true, 'noiseDegrees': 3.4})),
      throwsFormatException,
    );
    expect(
      parse(
        content(trend: {'enabled': true, 'noiseDegrees': 3.38}),
      ).trendEnabled,
      isTrue,
    );
    final c = parse(content(trend: {'enabled': true, 'noiseDegrees': 3.2}));
    expect(c.trendEnabled, isTrue);
    expect(c.trendNoiseDegrees, 3.2);
  });

  test('rejects malformed content', () {
    expect(() => PostureCheckContent.parse('[]'), throwsFormatException);
    expect(() => parse(content()..remove('trend')), throwsFormatException);
    expect(
      () => parse(content(trend: {'enabled': 'no'})),
      throwsFormatException,
    );
    expect(() => parse(content()..['setupSteps'] = []), throwsFormatException);
    expect(() => parse(content()..['setupSteps'] = [1]), throwsFormatException);
    expect(
      () => parse(content()..remove('explanation')),
      throwsFormatException,
    );
  });
}
