import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

/// Home's week strip and session count (R4).
void main() {
  group('WeekActivity', () {
    // Thursday 10 Dec 2026.
    final thursday = DateTime(2026, 12, 10, 15, 30);

    test('starts on Monday at midnight and marks today', () {
      final week = WeekActivity.of(thursday, const []);
      expect(week.monday, DateTime(2026, 12, 7));
      expect(week.today, 3);
      expect(week.done, List.filled(7, false));
      expect(week.sessions, 0);
    });

    test('counts every finished run of the week, and marks its day', () {
      final week = WeekActivity.of(thursday, [
        DateTime(2026, 12, 7, 0, 0), // Monday, first instant
        DateTime(2026, 12, 7, 18), // Monday again
        DateTime(2026, 12, 8, 9), // Tuesday
        DateTime(2026, 12, 13, 23, 59), // Sunday, later this week
      ]);
      expect(week.sessions, 4);
      expect(week.done, [true, true, false, false, false, false, true]);
    });

    test('leaves out runs of the week before and the week after', () {
      final week = WeekActivity.of(thursday, [
        DateTime(2026, 12, 6, 23, 59, 59), // Sunday before
        DateTime(2026, 12, 14), // next Monday
      ]);
      expect(week.sessions, 0);
      expect(week.done, List.filled(7, false));
    });

    test('a new week starts empty: nothing carries over (no streak)', () {
      final runs = [DateTime(2026, 12, 9, 8), DateTime(2026, 12, 13, 8)];
      final sunday = WeekActivity.of(DateTime(2026, 12, 13, 20), runs);
      final monday = WeekActivity.of(DateTime(2026, 12, 14, 7), runs);
      expect(sunday.sessions, 2);
      expect(sunday.today, 6);
      expect(monday.sessions, 0);
      expect(monday.today, 0);
      expect(monday.monday, DateTime(2026, 12, 14));
    });

    test('a week across a month and a year boundary', () {
      // Thursday 31 Dec 2026; its Monday is 28 Dec, the next 4 Jan.
      final week = WeekActivity.of(DateTime(2026, 12, 31, 12), [
        DateTime(2026, 12, 28, 6),
        DateTime(2027, 1, 3, 21),
        DateTime(2027, 1, 4, 1),
      ]);
      expect(week.monday, DateTime(2026, 12, 28));
      expect(week.sessions, 2);
      expect(week.done, [true, false, false, false, false, false, true]);
    });
  });

  group('lastRoutineRun', () {
    int? pick(List<RunSource> runs) => lastRoutineRun(
      runs,
      isRoutine: (id) => id == 7,
      isPreset: (id) => id == 'upper_body',
    );

    test('the newest run of a stored routine or an offered preset', () {
      expect(pick([(routineId: 7, presetId: null)]), 0);
      expect(pick([(routineId: null, presetId: 'upper_body')]), 0);
    });

    test('passes over single exercises, deleted routines and presets '
        'no longer offered', () {
      expect(
        pick([
          (routineId: null, presetId: null), // single exercise
          (routineId: 3, presetId: null), // routine deleted since
          (routineId: null, presetId: 'gone'), // preset not offered
          (routineId: 7, presetId: null),
        ]),
        3,
      );
    });

    test('null when no run qualifies', () {
      expect(pick([]), isNull);
      expect(pick([(routineId: null, presetId: null)]), isNull);
    });
  });
}
