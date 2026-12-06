import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

final _day1 = DateTime.utc(2026, 12, 1, 9);

CompletedSet _set(String exerciseId, DateTime at, List<List<String>> flags) =>
    CompletedSet(
      exerciseId: exerciseId,
      exerciseName: 'Name of $exerciseId',
      startedAt: at,
      finishedAt: at.add(const Duration(minutes: 1)),
      isHold: false,
      held: Duration.zero,
      reps: [
        for (final (i, f) in flags.indexed)
          RepResult(
            number: i + 1,
            completedAt: Duration(seconds: i + 1),
            flaggedRules: f,
          ),
      ],
    );

ExerciseEntry _entry(
  int id,
  String exerciseId,
  DateTime at, {
  List<List<List<String>>> sets = const [
    [[], []],
  ],
  bool finished = true,
}) => ExerciseEntry(
  id: id,
  exerciseId: exerciseId,
  exerciseName: 'Name of $exerciseId',
  startedAt: at,
  finishedAt: finished ? at.add(const Duration(minutes: 5)) : null,
  sets: [for (final s in sets) _set(exerciseId, at, s)],
);

void main() {
  group('historySections (M10)', () {
    test('no entries, no sections', () {
      expect(historySections([], ['wall_slide']), isEmpty);
    });

    test('one section per exercise with entries, in catalogue order', () {
      final sections = historySections(
        [
          _entry(1, 'wall_slide', _day1),
          _entry(2, 'split_squat', _day1.add(const Duration(days: 1))),
        ],
        ['split_squat', 'wall_slide', 'unused'],
      );
      expect(sections.map((s) => s.exerciseId), ['split_squat', 'wall_slide']);
    });

    test('an exercise not in the catalogue comes after, by newest entry, '
        'so no run is hidden', () {
      final sections = historySections(
        [
          _entry(1, 'old_a', _day1),
          _entry(2, 'old_b', _day1.add(const Duration(days: 2))),
          _entry(3, 'wall_slide', _day1.add(const Duration(days: 1))),
        ],
        ['wall_slide'],
      );
      expect(sections.map((s) => s.exerciseId), [
        'wall_slide',
        'old_b',
        'old_a',
      ]);
    });

    test('an id listed twice in the catalogue gets one section', () {
      final sections = historySections(
        [_entry(1, 'wall_slide', _day1)],
        ['wall_slide', 'wall_slide'],
      );
      expect(sections, hasLength(1));
    });

    test('entries newest first by start time, then id, whatever the input '
        'order', () {
      final sections = historySections(
        [
          _entry(1, 'wall_slide', _day1),
          _entry(3, 'wall_slide', _day1.add(const Duration(days: 1))),
          _entry(2, 'wall_slide', _day1.add(const Duration(days: 1))),
        ],
        ['wall_slide'],
      );
      expect(sections.single.entries.map((e) => e.id), [3, 2, 1]);
      expect(sections.single.exerciseName, 'Name of wall_slide');
    });

    test('chart: reps without a form cue out of all reps per entry, summed '
        'over its sets, oldest first', () {
      final sections = historySections(
        [
          _entry(
            1,
            'wall_slide',
            _day1,
            sets: [
              [
                [],
                ['uneven_elbow_height'],
                [],
              ],
              [
                ['a', 'b'],
                [],
              ],
            ],
          ),
          _entry(2, 'wall_slide', _day1.add(const Duration(days: 1))),
        ],
        ['wall_slide'],
      );
      final chart = sections.single.chart;
      expect(chart.map((p) => p.entryId), [1, 2]);
      expect(chart[0].withoutCue, 3);
      expect(chart[0].total, 5);
      expect(chart[0].withCue, 2);
      expect(chart[1].withoutCue, 2);
      expect(chart[1].total, 2);
      expect(chart[0].startedAt, _day1);
    });

    test('chart keeps unfinished entries and marks them (developer, M10)', () {
      final chart = historySections(
        [_entry(1, 'wall_slide', _day1, finished: false)],
        ['wall_slide'],
      ).single.chart;
      expect(chart.single.finished, isFalse);
      expect(chart.single.total, 2);
    });

    test('chart shows the newest $historyChartEntries entries; the list '
        'keeps them all', () {
      final entries = [
        for (var i = 1; i <= 12; i++)
          _entry(i, 'wall_slide', _day1.add(Duration(days: i))),
      ];
      final section = historySections(entries, ['wall_slide']).single;
      expect(section.entries, hasLength(12));
      expect(section.chart.map((p) => p.entryId), [
        for (var i = 3; i <= 12; i++) i,
      ]);
    });

    test('chartEntries can be set and must be at least 1', () {
      final entries = [
        for (var i = 1; i <= 3; i++)
          _entry(i, 'wall_slide', _day1.add(Duration(days: i))),
      ];
      expect(
        historySections(entries, [
          'wall_slide',
        ], chartEntries: 2).single.chart.map((p) => p.entryId),
        [2, 3],
      );
      expect(
        () => historySections(entries, ['wall_slide'], chartEntries: 0),
        throwsArgumentError,
      );
    });

    test('sections and their lists are unmodifiable', () {
      final section = historySections(
        [_entry(1, 'wall_slide', _day1)],
        ['wall_slide'],
      ).single;
      expect(() => section.entries.clear(), throwsUnsupportedError);
      expect(() => section.chart.clear(), throwsUnsupportedError);
    });
  });
}
