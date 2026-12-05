import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';

/// The disclaimer keeps the safety advice (D43(g), CLAUDE.md hard rule).
/// These tests catch an advice line being dropped or weakened.
void main() {
  final all = [disclaimerIntro, ...disclaimerPoints].join(' ');

  test('says the app does not diagnose or treat and does not replace a '
      'health professional', () {
    expect(all, contains('does not diagnose or treat any condition'));
    expect(all, contains('does not replace advice from a health professional'));
  });

  test('advises checking with a doctor or physiotherapist first', () {
    expect(
      all,
      contains(
        'Check with a doctor or physiotherapist before starting any new '
        'exercise programme.',
      ),
    );
  });

  test('advises stopping on pain, dizziness or feeling wrong', () {
    expect(
      all,
      contains(
        'Stop if an exercise causes pain, dizziness or feels wrong, and speak '
        'to a health professional.',
      ),
    );
  });

  test('has the title, the pace advice and the accept button as drafted', () {
    expect(disclaimerTitle, 'Before you start');
    expect(disclaimerPoints, hasLength(3));
    expect(
      disclaimerPoints.last,
      'Go at your own pace and stay within what feels comfortable.',
    );
    expect(disclaimerAccept, 'I understand');
  });
}
