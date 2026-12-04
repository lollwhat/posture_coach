import '../coaching/exercise.dart';
import '../coaching/form_rule.dart';
import '../coaching/measurement.dart' show MeasureContext, Side;
import '../coaching/movement.dart';
import '../demo/make_demonstration.dart';
import '../fixtures/pose_fixture.dart';
import 'cue_evaluation.dart';

/// A rep that may be used as a demonstration (M5, D43(i)), with how far it
/// stayed from the exercise's form-rule thresholds.
final class DemonstrationCandidate {
  DemonstrationCandidate({
    required this.take,
    required this.rep,
    required this.margin,
    required this.speed,
    required Map<String, double> statistics,
  }) : statistics = Map.unmodifiable(statistics);

  /// Name of the fixture, as given to [demonstrationCandidates].
  final String take;

  /// 1-based rep number, as the shipped definition counts reps on [take].
  final int rep;

  /// The smallest relative margin over every enabled rule (see
  /// [demonstrationCandidates]). Larger is further from every cue.
  final double margin;

  /// The fastest landmark move in the rep's clip, in body sizes per second
  /// ([fastestMove]); at most [demonstrationMaxSpeed].
  final double speed;

  /// Each enabled rule's per-rep statistic ([ruleStatistics]), by rule id.
  final Map<String, double> statistics;

  @override
  String toString() =>
      'DemonstrationCandidate($take rep $rep, margin '
      '${margin.toStringAsFixed(3)}, speed ${speed.toStringAsFixed(2)}, '
      '$statistics)';
}

/// The reps of a **tuning** take that may be used as a demonstration, by
/// the developer's definition of the "cleanest" rep (4 Dec; D43(i)): a rep
/// the script labels normal (no deliberate fault), that no form rule
/// flagged, ranked by how far it stayed from every enabled rule's
/// threshold.
///
/// For each enabled rule, the margin is the distance from the rep's
/// statistic (the value the rule compares, [ruleStatistics]) to the
/// threshold, on the side where the rule does not fire, divided by the
/// threshold's size, so that rules in different units give numbers of a
/// similar order (only loosely comparable: for an angle it is relative to
/// 0°, not to the angle's range):
/// `(threshold - statistic) / |threshold|` for `greaterThan`,
/// `(statistic - threshold) / |threshold|` for `lessThan`. A rep's margin is
/// the smallest over its rules. A rep is left out if its margin is below 0
/// (a rule fired) or any rule could not measure it (statistic `null`).
///
/// A rep whose clip has a tracking glitch, a landmark moving faster than
/// [demonstrationMaxSpeed] between two frames (developer's choice, 4 Dec),
/// is left out too, as [makeDemonstration] would refuse it.
///
/// Only the enabled rules count, so this measures distance from the app's
/// own cues and nothing else: with the shipped data, the split squat's
/// trunk lean and the wall slide's half range are not judged.
///
/// Returns nothing for a take whose counted reps differ from the script's,
/// since reps cannot then be matched to their labels by position.
///
/// Throws [ArgumentError] for a take that is not in the tuning set (D26:
/// held-out takes are not used to choose anything), a fixture of another
/// exercise, an exercise with no enabled rule, an enabled rule whose
/// threshold is 0, or (from [ruleStatistics]) an enabled frame rule with no
/// minimum duration.
List<DemonstrationCandidate> demonstrationCandidates({
  required String take,
  required ExerciseDefinition exercise,
  required PoseFixture fixture,
  Side? nearSide,
}) {
  if (fixture.header.exercise != exercise.id) {
    throw ArgumentError(
      '$take is a ${fixture.header.exercise} take, not ${exercise.id}',
    );
  }
  if (TakeSet.fromNotes(fixture.header.notes) != TakeSet.tuning) {
    throw ArgumentError(
      '$take is not a tuning take; demonstrations are chosen from tuning '
      'takes only (D26)',
    );
  }
  final rules = [...exercise.rules.where((r) => r.enabled)];
  if (rules.isEmpty) {
    throw ArgumentError('${exercise.id} has no enabled form rule to rank by');
  }
  for (final rule in rules) {
    if (rule.threshold == 0) {
      throw ArgumentError(
        'Rule ${rule.id} has threshold 0; a relative margin is undefined',
      );
    }
  }
  final statistics = <FormRule, List<double?>>{
    for (final rule in rules)
      rule: ruleStatistics(
        exercise: exercise,
        rule: rule,
        fixture: fixture,
        nearSide: nearSide,
        minDuration: rule.minDuration,
      ),
  };
  // The same context as makeDemonstration's session: clip points all have
  // likelihood 1, so the likelihood setting does not matter here.
  final context = MeasureContext(
    view: exercise.cameraView,
    nearSide: exercise.needsNearSide ? nearSide : null,
  );
  final faults = fixture.labels.script.repFaults;
  final counted = statistics.values.first.length;
  if (counted != faults.length) return const [];

  final candidates = <DemonstrationCandidate>[];
  reps:
  for (var i = 0; i < counted; i++) {
    if (faults[i] != null) continue;
    var margin = double.infinity;
    final values = <String, double>{};
    for (final rule in rules) {
      final statistic = statistics[rule]![i];
      if (statistic == null) continue reps;
      // Enabled rules always have a threshold.
      final threshold = rule.threshold!;
      final m = switch (rule.comparison) {
        Comparison.greaterThan => threshold - statistic,
        Comparison.lessThan => statistic - threshold,
      };
      values[rule.id] = statistic;
      if (m / threshold.abs() < margin) margin = m / threshold.abs();
    }
    if (margin < 0) continue;
    // Any refusal here other than the tracking check would mean the
    // ranking and makeDemonstration disagree on counts or flags: let it
    // propagate as a bug. The tracking limit is applied below.
    final clip = makeDemonstration(
      exercise: exercise,
      fixture: fixture,
      sourceFixture: take,
      rep: i + 1,
      nearSide: exercise.needsNearSide ? nearSide : null,
      maxSpeed: double.infinity,
    );
    final speed = fastestMove(clip, context)!.speed;
    if (speed > demonstrationMaxSpeed) continue;
    candidates.add(
      DemonstrationCandidate(
        take: take,
        rep: i + 1,
        margin: margin,
        speed: speed,
        statistics: values,
      ),
    );
  }
  return candidates;
}

/// [candidates] from any number of takes, largest margin first; ties keep
/// their given order.
List<DemonstrationCandidate> rankDemonstrationCandidates(
  Iterable<DemonstrationCandidate> candidates,
) {
  final indexed = [...candidates.indexed];
  indexed.sort((a, b) {
    final byMargin = b.$2.margin.compareTo(a.$2.margin);
    return byMargin != 0 ? byMargin : a.$1.compareTo(b.$1);
  });
  return [for (final (_, c) in indexed) c];
}
