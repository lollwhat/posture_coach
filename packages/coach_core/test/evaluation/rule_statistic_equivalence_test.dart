/// The evaluation tool predicts each rep's flag from one number per rep
/// (`ruleStatistics`) instead of re-running the app for every threshold.
/// These tests check that prediction against the app's own
/// `CoachingSession` with the threshold written into the exercise data, on
/// every committed recording, at thresholds between and on the statistics.
library;

import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

const _assets = '../../assets/exercises';

Map<String, Object?> _json(String exercise) =>
    jsonDecode(File('$_assets/$exercise.json').readAsStringSync())
        as Map<String, Object?>;

/// [base] with rule [ruleId] enabled at [threshold], and optionally its
/// comparison flipped.
ExerciseDefinition _withThreshold(
  Map<String, Object?> base,
  String ruleId, {
  required double threshold,
  double? minDurationMs,
  String? comparison,
}) {
  final copy = jsonDecode(jsonEncode(base)) as Map<String, Object?>;
  for (final r in (copy['rules']! as List).cast<Map<String, Object?>>()) {
    if (r['id'] != ruleId) continue;
    r['threshold'] = threshold;
    r['coolDownMs'] = 0;
    r['status'] = 'provisional';
    if (minDurationMs != null) r['minDurationMs'] = minDurationMs;
    if (comparison != null) r['comparison'] = comparison;
  }
  return ExerciseDefinition.fromJson(copy);
}

List<PoseFixture> _fixtures(String exercise) =>
    (Directory('test/fixtures/recorded')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
        .map((f) => PoseFixture.decode(f.readAsStringSync()))
        .where((f) => f.header.exercise == exercise)
        .toList();

/// Thresholds that exercise every boundary: each statistic itself (where
/// strict comparisons matter), just either side, and the midpoints.
List<double> _probes(List<double?> stats) {
  final s = {for (final v in stats) ?v}.toList()..sort();
  return {
    for (final v in s) ...[v, v - 1e-6, v + 1e-6],
    for (var i = 0; i + 1 < s.length; i++) (s[i] + s[i + 1]) / 2,
  }.toList();
}

void _check({
  required String exercise,
  required String ruleId,
  double? minDurationMs,
  String? comparison,
}) {
  final base = _json(exercise);
  final fixtures = _fixtures(exercise);
  expect(fixtures, isNotEmpty);
  var checked = 0;
  for (final fixture in fixtures) {
    // Statistics are threshold-free; any threshold gives the same.
    final probeExercise = _withThreshold(
      base,
      ruleId,
      threshold: 0,
      minDurationMs: minDurationMs,
      comparison: comparison,
    );
    final rule = probeExercise.rules.firstWhere((r) => r.id == ruleId);
    final stats = ruleStatistics(
      exercise: probeExercise,
      rule: rule,
      fixture: fixture,
      minDuration: minDurationMs == null
          ? null
          : Duration(microseconds: (minDurationMs * 1000).round()),
    );
    for (final t in _probes(stats)) {
      final ex = _withThreshold(
        base,
        ruleId,
        threshold: t,
        minDurationMs: minDurationMs,
        comparison: comparison,
      );
      final session = CoachingSession(
        exercise: ex,
        nearSide: ex.setup.nearSide,
      );
      final real = <bool>[];
      for (final f in fixture.frames) {
        final rep = session.addFrame(f).completedRep;
        if (rep != null) real.add(rep.flaggedRules.contains(ruleId));
      }
      expect(real.length, stats.length, reason: 'rep count, threshold $t');
      final predicted = [for (final s in stats) fires(rule.comparison, s, t)];
      expect(
        predicted,
        real,
        reason: '${fixture.header.recordedAt} threshold $t',
      );
      checked += real.length;
    }
  }
  // Guard against a vacuous pass (no reps counted anywhere).
  expect(checked, greaterThan(0));
}

void main() {
  test('repMinimum, greaterThan: split squat partial_depth', () {
    _check(exercise: 'split_squat', ruleId: 'partial_depth');
  });

  test('repMaximum, lessThan: wall slide partial_range', () {
    _check(exercise: 'wall_slide', ruleId: 'partial_range');
  });

  for (final ms in [0.0, 100.0, 300.0, 800.0]) {
    test('frame, greaterThan, held $ms ms: uneven_elbow_height', () {
      _check(
        exercise: 'wall_slide',
        ruleId: 'uneven_elbow_height',
        minDurationMs: ms,
      );
    });

    test('frame, lessThan, held $ms ms: uneven_elbow_height flipped', () {
      _check(
        exercise: 'wall_slide',
        ruleId: 'uneven_elbow_height',
        minDurationMs: ms,
        comparison: 'lessThan',
      );
    });
  }

  test('a frame rule needs a minimum duration', () {
    final ex = _withThreshold(
      _json('wall_slide'),
      'uneven_elbow_height',
      threshold: 1,
      minDurationMs: 100,
    );
    expect(
      () => ruleStatistics(
        exercise: ex,
        rule: ex.rules.first,
        fixture: _fixtures('wall_slide').first,
      ),
      throwsArgumentError,
    );
  });
}
