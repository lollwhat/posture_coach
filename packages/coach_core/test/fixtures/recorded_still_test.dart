import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';

/// Regression tests for phantom split squat reps (FC-6, D12): standing in
/// the split stance without doing reps must count none.
///
/// On the iPhone on 29 Nov 2026 (O2 run, docs/evaluation/o2-timing.md),
/// standing still with slightly bent knees counted reps 0.08 to 0.58 s
/// apart with the rep levels alone (top 129, bottom 125 degrees). The
/// developer then recorded two still takes on 28 Nov 2026 UTC (iPhone 16
/// Plus, front camera, left side near, left foot forward), committed here
/// unchanged. Their header carries the split_squat_side_v2 recording script
/// because the recorder needs one; no reps were done, so they live outside
/// `recorded/`, whose tests expect the script's 11 reps.
///
/// - 16:53:50Z: standing almost straight (knee median about 149 degrees).
///   The levels alone already count 0.
/// - 16:55:55Z: a quarter-depth hold (knee median about 128 degrees, between
///   the two levels). The levels alone count 7: lowering into the hold and
///   rising only partly back, then jitter around the hold.
///
/// These two takes and tuning takes 1, 3 and 5 of 28 Nov set the split
/// squat's minimum excursion (assets/exercises/split_squat.json, `source`).
const _takes = {
  '20261128T165350Z': 'near-straight stance',
  '20261128T165555Z': 'quarter-depth hold',
};

void main() {
  late ExerciseDefinition splitSquat;
  setUpAll(
    () async => splitSquat = (await loadShipped()).exercises['split_squat']!,
  );

  test('both still takes are committed', () {
    final names = Directory(
      'test/fixtures/recorded_still',
    ).listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toSet();
    expect(names, {
      for (final k in _takes.keys)
        'split_squat_side_v2_front_developer_$k.json',
    });
  });

  for (final MapEntry(key: stamp, value: what) in _takes.entries) {
    test('$what ($stamp) counts 0 reps (FC-6)', () {
      final fixture = PoseFixture.decode(
        File(
          'test/fixtures/recorded_still/'
          'split_squat_side_v2_front_developer_$stamp.json',
        ).readAsStringSync(),
      );
      expect(fixture.header.exercise, 'split_squat');
      final s = CoachingSession(exercise: splitSquat, nearSide: Side.left);
      final results = [for (final f in fixture.frames) s.addFrame(f)];
      // The take is long enough to matter and mostly measurable.
      expect(fixture.frames.last.timestamp, greaterThan(Duration(seconds: 20)));
      expect(
        results.where((r) => r.driver != null).length,
        greaterThan(fixture.frames.length * 0.8),
      );
      expect(s.repCount, 0);
    });
  }
}
