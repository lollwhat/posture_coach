import 'dart:math' as math;

import '../coaching/coaching_session.dart';
import '../coaching/exercise.dart';
import '../coaching/form_rule.dart';
import '../coaching/measurement.dart';
import '../coaching/movement.dart';
import '../fixtures/pose_fixture.dart';
import 'statistics.dart';

/// Which half of the D26 split a take belongs to.
///
/// Thresholds are chosen on tuning takes only; held-out takes are used only
/// to report how the chosen threshold performs (D26, O3).
enum TakeSet {
  tuning,
  heldOut;

  /// Reads the set from a fixture's notes, e.g. `take 3 of 6, tuning` or
  /// `take 4 of 6, held-out`. Returns `null` if neither word is there.
  ///
  /// Throws [FormatException] if both are, so a take is never in both sets.
  static TakeSet? fromNotes(String notes) {
    final tuning = RegExp(r'\btuning\b', caseSensitive: false).hasMatch(notes);
    final heldOut = RegExp(
      r'\bheld[- ]out\b',
      caseSensitive: false,
    ).hasMatch(notes);
    if (tuning && heldOut) {
      throw FormatException(
        'Notes name both "tuning" and "held-out"; a take is in one set only',
        notes,
      );
    }
    return tuning
        ? TakeSet.tuning
        : heldOut
        ? TakeSet.heldOut
        : null;
  }

  String get label => switch (this) {
    tuning => 'tuning',
    heldOut => 'held-out',
  };
}

/// Corrections to a take's script labels, written by the developer after
/// the take (D26: "a bad rep gets labelled, not hidden").
///
/// Rep numbers are 1-based script positions.
final class RepRelabel {
  RepRelabel({
    Set<int> exclude = const {},
    Map<int, String?> relabel = const {},
    this.reason = '',
  }) : exclude = Set.unmodifiable(exclude),
       relabel = Map.unmodifiable(relabel) {
    final both = this.exclude.intersection(this.relabel.keys.toSet());
    if (both.isNotEmpty) {
      throw FormatException('Reps $both are both excluded and relabelled');
    }
    for (final n in [...this.exclude, ...this.relabel.keys]) {
      if (n < 1) throw FormatException('Rep numbers start at 1, got $n');
    }
  }

  /// Reads `{"reason": "...", "exclude": [7], "relabel": {"8": null}}`.
  ///
  /// Throws [FormatException] if malformed.
  factory RepRelabel.fromJson(Map<String, Object?> json) {
    int rep(Object? v) => switch (v) {
      final int n => n,
      final String s when int.tryParse(s) != null => int.parse(s),
      _ => throw FormatException('Relabel: rep numbers must be ints, got $v'),
    };
    for (final key in json.keys) {
      if (!const {'reason', 'exclude', 'relabel'}.contains(key)) {
        throw FormatException('Relabel: unknown key "$key"');
      }
    }
    return RepRelabel(
      reason: switch (json['reason']) {
        final String s when s.trim().isNotEmpty => s,
        _ => throw const FormatException('Relabel: "reason" is required'),
      },
      exclude: switch (json['exclude']) {
        null => const {},
        final List<Object?> l => {for (final v in l) rep(v)},
        _ => throw const FormatException('Relabel: "exclude" must be a list'),
      },
      relabel: switch (json['relabel']) {
        null => const {},
        final Map<String, Object?> m => {
          for (final MapEntry(:key, :value) in m.entries)
            rep(key): switch (value) {
              null => null,
              final String s => s,
              _ => throw const FormatException(
                'Relabel: a new label is a fault name or null',
              ),
            },
        },
        _ => throw const FormatException('Relabel: "relabel" must be a map'),
      },
    );
  }

  final Set<int> exclude;
  final Map<int, String?> relabel;
  final String reason;
}

/// One rep the app counted, with the label the script (and any relabel)
/// gives it and the rule's per-rep statistic.
final class RepObservation {
  const RepObservation({
    required this.number,
    required this.fault,
    required this.statistic,
  });

  /// 1-based rep number; script position and app count agree (see
  /// [TakeObservation.aligned]).
  final int number;

  /// The deliberate fault for this rep, or `null` for an ordinary rep.
  final String? fault;

  /// The value the rule compares with its threshold for this rep (see
  /// [ruleStatistics]), or `null` if the rule could not measure anything in
  /// the rep, in which case it never fires.
  final double? statistic;
}

/// What one take gives for one rule.
final class TakeObservation {
  TakeObservation({
    required this.name,
    required this.set,
    required this.expectedReps,
    required this.countedReps,
    required List<RepObservation> reps,
    required this.excludedReps,
  }) : reps = List.unmodifiable(reps);

  final String name;
  final TakeSet? set;
  final int expectedReps;
  final int countedReps;

  /// Empty when the take is not [aligned].
  final List<RepObservation> reps;

  /// Reps left out by a [RepRelabel].
  final int excludedReps;

  /// App reps can be matched to script reps by position only when the app
  /// counted exactly the scripted number. Otherwise the take is reported and
  /// left out of the agreement figures rather than guessed at.
  bool get aligned => countedReps == expectedReps;
}

/// Converts a rule id to its script fault label, e.g. `partial_depth` to
/// `partialDepth`.
String faultForRule(String ruleId) => ruleId.replaceAllMapped(
  RegExp('_([a-z0-9])'),
  (m) => m.group(1)!.toUpperCase(),
);

/// Runs [exercise] over [fixture] with the app's own [CoachingSession] and
/// returns, for each counted rep, the statistic that decides whether
/// [rule] flags that rep at any threshold.
///
/// The rule fires on a rep exactly when
/// `rule.comparison.test(statistic, threshold)` (an equivalence test in
/// `test/evaluation/` checks this against the real evaluator):
///
/// - `repMinimum` / `repMaximum`: the lowest / highest value in the rule's
///   active phases during the rep.
/// - `frame`: for `greaterThan`, the highest value the measurement stayed
///   above, without a break, for at least [minDuration]; for `lessThan`,
///   the lowest value it stayed below. A frame outside the active phases or
///   not measurable breaks the run, as in the evaluator.
///
/// [minDuration] is required for frame rules and ignored otherwise. The
/// rule's threshold in [exercise] is ignored.
List<double?> ruleStatistics({
  required ExerciseDefinition exercise,
  required FormRule rule,
  required PoseFixture fixture,
  Side? nearSide,
  Duration? minDuration,
}) {
  if (rule.evaluation == RuleEvaluation.frame && minDuration == null) {
    throw ArgumentError('Frame rule ${rule.id} needs a minimum duration');
  }
  final session = CoachingSession(
    exercise: exercise,
    nearSide: nearSide ?? exercise.setup.nearSide,
  );
  final context = session.context;
  final greater = rule.comparison == Comparison.greaterThan;
  final stats = <double?>[];

  // repMinimum / repMaximum.
  double? extreme;

  // Frame rules: the current unbroken run of measurable active frames.
  final runTimes = <Duration>[];
  final runValues = <double>[];
  double? best;

  for (final raw in fixture.frames) {
    final r = session.addFrame(raw);
    final frame = r.smoothed;
    final active = frame != null && rule.activePhases.contains(r.phase);
    final value = active ? rule.measurement.measure(frame, context) : null;
    switch (rule.evaluation) {
      case RuleEvaluation.repMinimum || RuleEvaluation.repMaximum:
        if (value != null) {
          final isMin = rule.evaluation == RuleEvaluation.repMinimum;
          if (extreme == null || (isMin ? value < extreme : value > extreme)) {
            extreme = value;
          }
        }
      case RuleEvaluation.frame:
        if (value == null) {
          runTimes.clear();
          runValues.clear();
        } else {
          runTimes.add(r.timestamp);
          runValues.add(value);
          // The latest start i with t_now - t_i >= minDuration gives the
          // shortest qualifying window, so the most extreme bound.
          final now = r.timestamp;
          double? bound;
          for (var i = runTimes.length - 1; i >= 0; i--) {
            final v = runValues[i];
            bound = bound == null
                ? v
                : greater
                ? math.min(bound, v)
                : math.max(bound, v);
            if (now - runTimes[i] >= minDuration!) {
              if (best == null || (greater ? bound > best : bound < best)) {
                best = bound;
              }
              break;
            }
          }
        }
    }
    if (r.completedRep != null) {
      stats.add(rule.evaluation == RuleEvaluation.frame ? best : extreme);
      extreme = null;
      best = null;
    }
  }
  return stats;
}

/// Builds a [TakeObservation] for [rule] on [fixture].
TakeObservation observeTake({
  required String name,
  required ExerciseDefinition exercise,
  required FormRule rule,
  required PoseFixture fixture,
  Side? nearSide,
  Duration? minDuration,
  RepRelabel? relabel,
}) {
  if (fixture.header.exercise != exercise.id) {
    throw ArgumentError(
      '$name is a ${fixture.header.exercise} take, not ${exercise.id}',
    );
  }
  final stats = ruleStatistics(
    exercise: exercise,
    rule: rule,
    fixture: fixture,
    nearSide: nearSide,
    minDuration: minDuration,
  );
  final faults = fixture.labels.script.repFaults;
  final aligned = stats.length == faults.length;
  final reps = <RepObservation>[];
  var excluded = 0;
  if (aligned) {
    for (var i = 0; i < stats.length; i++) {
      final n = i + 1;
      if (relabel?.exclude.contains(n) ?? false) {
        excluded++;
        continue;
      }
      final fault = (relabel?.relabel.containsKey(n) ?? false)
          ? relabel!.relabel[n]
          : faults[i];
      reps.add(RepObservation(number: n, fault: fault, statistic: stats[i]));
    }
  }
  if (relabel != null) {
    for (final n in [...relabel.exclude, ...relabel.relabel.keys]) {
      if (n > faults.length) {
        throw ArgumentError('$name: relabel names rep $n of ${faults.length}');
      }
    }
  }
  return TakeObservation(
    name: name,
    set: TakeSet.fromNotes(fixture.header.notes),
    expectedReps: faults.length,
    countedReps: stats.length,
    reps: reps,
    excludedReps: excluded,
  );
}

/// Whether [rule] fires on a rep with [statistic] at [threshold].
bool fires(Comparison comparison, double? statistic, double threshold) =>
    statistic != null && comparison.test(statistic, threshold);

/// Per-rep agreement between the app and the labels for one cue (O3, D26).
///
/// - **Positive** reps carry the cue's target fault; every other rep is
///   negative, both ordinary reps and reps with a different fault.
/// - [catchRate]: share of positive reps the rule flagged (D26 (a)).
/// - [falseCueRate]: share of ordinary reps flagged (D26 (b)).
/// - [otherFaultRate]: share of reps with a different fault flagged,
///   reported separately because those reps are not ordinary.
/// - [kappa]: Cohen's kappa over every rep, flagged against positive.
final class CueAgreement {
  CueAgreement({
    required this.caught,
    required this.missed,
    required this.falseOnOrdinary,
    required this.cleanOrdinary,
    required this.firedOnOther,
    required this.quietOnOther,
  });

  /// Tallies [reps] for [targetFault] at [threshold].
  factory CueAgreement.of(
    Iterable<RepObservation> reps, {
    required String targetFault,
    required Comparison comparison,
    required double threshold,
  }) {
    var tp = 0, fn = 0, fpOrd = 0, tnOrd = 0, fpOther = 0, tnOther = 0;
    for (final r in reps) {
      final flagged = fires(comparison, r.statistic, threshold);
      if (r.fault == targetFault) {
        flagged ? tp++ : fn++;
      } else if (r.fault == null) {
        flagged ? fpOrd++ : tnOrd++;
      } else {
        flagged ? fpOther++ : tnOther++;
      }
    }
    return CueAgreement(
      caught: tp,
      missed: fn,
      falseOnOrdinary: fpOrd,
      cleanOrdinary: tnOrd,
      firedOnOther: fpOther,
      quietOnOther: tnOther,
    );
  }

  final int caught;
  final int missed;
  final int falseOnOrdinary;
  final int cleanOrdinary;
  final int firedOnOther;
  final int quietOnOther;

  int get positives => caught + missed;
  int get ordinary => falseOnOrdinary + cleanOrdinary;
  int get other => firedOnOther + quietOnOther;
  int get negatives => ordinary + other;
  int get total => positives + negatives;

  Proportion get catchRate => Proportion(caught, positives);
  Proportion get falseCueRate => Proportion(falseOnOrdinary, ordinary);
  Proportion get otherFaultRate => Proportion(firedOnOther, other);

  /// Share of every negative rep flagged; the tuning objective uses this.
  Proportion get negativeFireRate =>
      Proportion(falseOnOrdinary + firedOnOther, negatives);

  /// Youden's J on every rep: catch rate minus the share of negative reps
  /// flagged. `null` without both positive and negative reps.
  double? get youden {
    final c = catchRate.value, f = negativeFireRate.value;
    return c == null || f == null ? null : c - f;
  }

  Kappa get kappa => Kappa.binary(
    bothYes: caught,
    labelOnly: missed,
    appOnly: falseOnOrdinary + firedOnOther,
    bothNo: cleanOrdinary + quietOnOther,
  );
}

/// One threshold tried during tuning.
final class ThresholdTrial {
  const ThresholdTrial(this.threshold, this.agreement);
  final double threshold;
  final CueAgreement agreement;
}

/// The result of [tuneThreshold].
final class TuningResult {
  TuningResult({required List<ThresholdTrial> trials, required this.chosen})
    : trials = List.unmodifiable(trials);

  /// Every candidate, in increasing threshold order.
  final List<ThresholdTrial> trials;
  final ThresholdTrial chosen;
}

/// Chooses a threshold for [targetFault] from tuning reps only (D26).
///
/// Candidates are the midpoints between consecutive distinct rep
/// statistics, so every way of splitting these reps is tried once. The
/// rule (fixed before the takes are seen; change it only before tuning):
///
/// 1. highest Youden's J ([CueAgreement.youden]);
/// 2. on a tie, the fewest flagged negative reps (fewer needless cues).
///
/// Two candidates with equal J and equal flagged negatives would flag the
/// same reps, which distinct candidates never do, so the choice is unique.
///
/// Throws [ArgumentError] if there are no positive or no negative reps, or
/// fewer than two distinct measurable statistics.
TuningResult tuneThreshold(
  List<RepObservation> reps, {
  required String targetFault,
  required Comparison comparison,
}) {
  if (!reps.any((r) => r.fault == targetFault)) {
    throw ArgumentError('No tuning reps labelled $targetFault');
  }
  if (!reps.any((r) => r.fault != targetFault)) {
    throw ArgumentError('No tuning reps without $targetFault');
  }
  final values = {for (final r in reps) ?r.statistic}.toList()..sort();
  if (values.length < 2) {
    throw ArgumentError('Fewer than two distinct measurable reps');
  }
  final trials = [
    for (var i = 0; i + 1 < values.length; i++)
      () {
        final t = (values[i] + values[i + 1]) / 2;
        return ThresholdTrial(
          t,
          CueAgreement.of(
            reps,
            targetFault: targetFault,
            comparison: comparison,
            threshold: t,
          ),
        );
      }(),
  ];
  final bestJ = trials.map((t) => t.agreement.youden!).reduce(math.max);
  final byJ = trials.where((t) => t.agreement.youden == bestJ).toList();
  int flaggedNeg(ThresholdTrial t) =>
      t.agreement.falseOnOrdinary + t.agreement.firedOnOther;
  final fewest = byJ.map(flaggedNeg).reduce(math.min);
  return TuningResult(
    trials: trials,
    chosen: byJ.singleWhere((t) => flaggedNeg(t) == fewest),
  );
}
