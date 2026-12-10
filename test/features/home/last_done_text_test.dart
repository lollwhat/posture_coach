import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/home/home_text.dart';

/// The routine card's "Last done" line on Home (sprint module R4).
void main() {
  final thursday = DateTime(2026, 12, 10, 16, 45);

  test('a run earlier the same day reads "today"', () {
    expect(
      lastDoneText(DateTime(2026, 12, 10, 0, 5), thursday),
      'Last done today',
    );
    expect(
      lastDoneText(DateTime(2026, 12, 10, 16, 40), thursday),
      'Last done today',
    );
  });

  test('an earlier day keeps the weekday and date', () {
    expect(
      lastDoneText(DateTime(2026, 12, 9, 23, 55), thursday),
      'Last done Wed 9 Dec',
    );
    expect(
      lastDoneText(DateTime(2026, 12, 8, 9), thursday),
      'Last done Tue 8 Dec',
    );
  });

  test('the same day and month a year earlier is not "today"', () {
    expect(
      lastDoneText(DateTime(2025, 12, 10, 9), thursday),
      'Last done Wed 10 Dec',
    );
  });
}
