import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';

const _recorded = 'test/fixtures/recorded';

/// 28 Nov wall slide take 1 (tuning): script reps 1-5 normal, 6-8 uneven
/// elbows, 9-11 half range; the shipped definition counts 11 and flags 7-9.
/// Per-rep uneven-elbow statistics of reps 1-5: 0.160, 0.165, 0.139, 0.119,
/// 0.089 (threshold 0.19, greaterThan).
const _take1 = 'wall_slide_front_v1_front_developer_20261128T085543Z.json';

/// Held-out take 2.
const _take2 = 'wall_slide_front_v1_front_developer_20261128T085619Z.json';

PoseFixture _load(String name) =>
    PoseFixture.decode(File('$_recorded/$name').readAsStringSync());

void main() {
  late ExerciseDefinition wallSlide;
  late PoseFixture take1;

  setUpAll(() async {
    wallSlide = (await loadShipped()).exercises['wall_slide']!;
    take1 = _load(_take1);
  });

  group('demonstrationCandidates', () {
    test('only normal, unflagged reps, with the relative margin', () {
      final c = demonstrationCandidates(
        take: _take1,
        exercise: wallSlide,
        fixture: take1,
      );
      expect([for (final x in c) x.rep], [1, 2, 3, 4, 5]);
      final rep5 = c.last;
      expect(rep5.take, _take1);
      expect(rep5.statistics.keys, ['uneven_elbow_height']);
      expect(rep5.statistics['uneven_elbow_height'], closeTo(0.089, 0.0005));
      expect(rep5.margin, closeTo((0.19 - 0.0891) / 0.19, 0.003));
    });

    test('a lessThan rule measures the margin the other way', () {
      // partial_range (repMaximum, lessThan) alone, at the bottom level
      // 1.35: every counted rep peaks above it, so its margin is
      // (peak - 1.35) / 1.35.
      final c = demonstrationCandidates(
        take: _take1,
        exercise: ExerciseDefinition.fromJson(
          jsonForRule('partial_range', 'lessThan', 1.35),
        ),
        fixture: take1,
      );
      expect([for (final x in c) x.rep], [1, 2, 3, 4, 5]);
      for (final x in c) {
        final s = x.statistics['partial_range']!;
        expect(s, greaterThan(1.35));
        expect(x.margin, closeTo((s - 1.35) / 1.35, 1e-9));
      }
    });

    test('leaves out a rep a rule fired on', () {
      // At 0.15, reps 1 (0.160) and 2 (0.165) would be cued.
      final c = demonstrationCandidates(
        take: _take1,
        exercise: ExerciseDefinition.fromJson(
          jsonForRule('uneven_elbow_height', 'greaterThan', 0.15),
        ),
        fixture: take1,
      );
      expect([for (final x in c) x.rep], [3, 4, 5]);
      expect(c.every((x) => x.margin >= 0), isTrue);
    });

    test('nothing when the count differs from the script', () {
      final cut = take1.trimmedAt(
        const Duration(seconds: 15),
        reason: 'test: drop the last reps',
      );
      final trimmed = PoseFixture(
        header: cut.header,
        labels: take1.labels,
        frames: cut.frames,
      );
      expect(
        demonstrationCandidates(
          take: _take1,
          exercise: wallSlide,
          fixture: trimmed,
        ),
        isEmpty,
      );
    });

    test('a rep\'s margin is the smallest over two rules', () {
      final json = wallSlideJson();
      json['rules'] = [
        for (final r
            in (json['rules']! as List<Object?>).cast<Map<String, Object?>>())
          r['id'] == 'partial_range'
              ? {...r, 'comparison': 'lessThan', 'threshold': 1.35}
              : r,
      ];
      final c = demonstrationCandidates(
        take: _take1,
        exercise: ExerciseDefinition.fromJson(json),
        fixture: take1,
      );
      expect([for (final x in c) x.rep], [1, 2, 3, 4, 5]);
      var fromElbows = 0, fromReach = 0;
      for (final x in c) {
        expect(x.statistics.keys, {'uneven_elbow_height', 'partial_range'});
        final elbows = (0.19 - x.statistics['uneven_elbow_height']!) / 0.19;
        final reach = (x.statistics['partial_range']! - 1.35) / 1.35;
        expect(x.margin, closeTo(elbows < reach ? elbows : reach, 1e-9));
        elbows < reach ? fromElbows++ : fromReach++;
      }
      // Both rules decide some rep, so neither "first rule" nor "last rule"
      // nor "largest" passes.
      expect(fromElbows, greaterThan(0));
      expect(fromReach, greaterThan(0));
    });

    test('a margin of exactly 0 is kept', () {
      final rule = wallSlide.rules.firstWhere(
        (r) => r.id == 'uneven_elbow_height',
      );
      final rep5 = ruleStatistics(
        exercise: wallSlide,
        rule: rule,
        fixture: take1,
        minDuration: rule.minDuration,
      )[4]!;
      final c = demonstrationCandidates(
        take: _take1,
        exercise: ExerciseDefinition.fromJson(
          jsonForRule('uneven_elbow_height', 'greaterThan', rep5),
        ),
        fixture: take1,
      );
      expect([for (final x in c) x.rep], [5]);
      expect(c.single.margin, 0);
    });

    test('leaves out a rep a rule cannot measure', () {
      // No left elbow in any frame: the elbow rule never measures, while
      // the driver (shoulders and wrists) still counts every rep.
      final noElbow = PoseFixture(
        header: take1.header,
        labels: take1.labels,
        frames: [
          for (final f in take1.frames)
            PoseFrame(
              timestamp: f.timestamp,
              imageWidth: f.imageWidth,
              imageHeight: f.imageHeight,
              landmarks: {...f.landmarks}..remove(Joint.leftElbow),
            ),
        ],
      );
      expect(
        demonstrationCandidates(
          take: _take1,
          exercise: wallSlide,
          fixture: noElbow,
        ),
        isEmpty,
      );
      expect(CoachingSession(exercise: wallSlide).repCountOver(noElbow), 11);
    });

    test('refuses a threshold of 0 before measuring anything', () {
      // A take with no normal rep still refuses.
      final allFaulty = PoseFixture(
        header: take1.header,
        labels: take1.labels,
        frames: take1.frames.take(10).toList(),
      );
      expect(
        () => demonstrationCandidates(
          take: _take1,
          exercise: ExerciseDefinition.fromJson(
            jsonForRule('uneven_elbow_height', 'greaterThan', 0),
          ),
          fixture: allFaulty,
        ),
        throwsArgumentError,
      );
    });

    test('leaves out a rep whose clip has a tracking glitch', () async {
      // Split squat take 5 (tuning), as recorded: every normal rep has a
      // foot index (toe) jump of 15.3 to 18.5 body sizes per second. The
      // leg-swap repair (M14) removes those jumps, so the take runs without
      // it here to keep a real recorded glitch (developer's choice, 7 Dec).
      const take5 = 'split_squat_side_v2_front_developer_20261128T095831Z.json';
      expect(
        demonstrationCandidates(
          take: take5,
          exercise: unrepairedSplitSquat(),
          fixture: _load(take5),
          nearSide: Side.left,
        ),
        isEmpty,
      );
      // With the repair, all five normal reps (script reps 1-5) are
      // candidates.
      final splitSquat = (await loadShipped()).exercises['split_squat']!;
      expect(
        demonstrationCandidates(
          take: take5,
          exercise: splitSquat,
          fixture: _load(take5),
          nearSide: Side.left,
        ),
        hasLength(5),
      );
      // Wall slide take 1: every candidate's speed is within the limit.
      final c = demonstrationCandidates(
        take: _take1,
        exercise: wallSlide,
        fixture: take1,
      );
      expect(c, hasLength(5));
      for (final x in c) {
        expect(x.speed, inInclusiveRange(1, demonstrationMaxSpeed));
      }
    });

    test('refuses a held-out take', () {
      expect(
        () => demonstrationCandidates(
          take: _take2,
          exercise: wallSlide,
          fixture: _load(_take2),
        ),
        throwsArgumentError,
      );
    });

    test('refuses an exercise with no enabled rule', () {
      final json = jsonForRule('none', 'greaterThan', 1);
      expect(
        () => demonstrationCandidates(
          take: _take1,
          exercise: ExerciseDefinition.fromJson(json),
          fixture: take1,
        ),
        throwsArgumentError,
      );
    });

    test('refuses a fixture of another exercise', () async {
      final splitSquat = (await loadShipped()).exercises['split_squat']!;
      expect(
        () => demonstrationCandidates(
          take: _take1,
          exercise: splitSquat,
          fixture: take1,
          nearSide: Side.left,
        ),
        throwsArgumentError,
      );
    });
  });

  group('rankDemonstrationCandidates', () {
    DemonstrationCandidate c(String take, int rep, double margin) =>
        DemonstrationCandidate(
          take: take,
          rep: rep,
          margin: margin,
          speed: 1,
          statistics: const {},
        );

    test('largest margin first, ties in the given order', () {
      final ranked = rankDemonstrationCandidates([
        c('a', 1, 0.2),
        c('a', 2, 0.5),
        c('b', 1, 0.2),
        c('b', 2, 0.1),
      ]);
      expect(
        [for (final x in ranked) '${x.take}${x.rep}'],
        ['a2', 'a1', 'b1', 'b2'],
      );
    });
  });
}

Map<String, Object?> wallSlideJson() =>
    jsonDecode(File('$assetDir/wall_slide.json').readAsStringSync())
        as Map<String, Object?>;

/// The shipped wall slide with only rule [id] enabled, at [comparison]
/// [threshold]; every other rule has no threshold (disabled).
Map<String, Object?> jsonForRule(
  String id,
  String comparison,
  double threshold,
) {
  final json = wallSlideJson();
  json['rules'] = [
    for (final r
        in (json['rules']! as List<Object?>).cast<Map<String, Object?>>())
      if (r['id'] == id)
        {...r, 'comparison': comparison, 'threshold': threshold}
      else
        {...r, 'threshold': null},
  ];
  return json;
}

extension on CoachingSession {
  int repCountOver(PoseFixture fixture) {
    for (final f in fixture.frames) {
      addFrame(f);
    }
    return repCount;
  }
}
