import 'dart:math' as math;

import '../coaching/coaching_session.dart';
import '../coaching/exercise.dart';
import '../coaching/form_rule.dart';
import '../coaching/measurement.dart';
import '../coaching/movement.dart';
import '../fixtures/dataset_source.dart';
import '../fixtures/pose_fixture.dart';
import 'rep_matching.dart';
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

  /// The set of [fixture]: a dataset fixture's header `set` (D50, checked
  /// against the pre-registered subject split, [rehab24_6Split]), otherwise
  /// its notes ([fromNotes]).
  ///
  /// Throws [FormatException] if a dataset fixture's notes name the other
  /// set, or its `set` disagrees with the split for its subject.
  static TakeSet? of(PoseFixture fixture) {
    final fromNotesSet = fromNotes(fixture.header.notes);
    final dataset = fixture.header.dataset;
    if (dataset == null) return fromNotesSet;
    if (dataset.name != 'REHAB24-6') {
      throw FormatException(
        'No pre-registered subject split for dataset "${dataset.name}"',
      );
    }
    final set = switch (dataset.set) {
      EvaluationSet.tuning => tuning,
      EvaluationSet.heldOut => heldOut,
    };
    if (fromNotesSet != null && fromNotesSet != set) {
      throw FormatException(
        'Header set is ${set.label} but the notes say ${fromNotesSet.label}',
        fixture.header.notes,
      );
    }
    final subject = fixture.header.subject;
    final person = int.parse(subject.substring(subject.indexOf(':') + 1));
    final planned = rehab24_6Split[person];
    if (planned == null) {
      throw FormatException(
        '$subject is not in the pre-registered subject split',
      );
    }
    if (planned != set) {
      throw FormatException(
        '$subject is ${planned.label} in the pre-registered split, but its '
        'header says ${set.label}',
      );
    }
    return set;
  }

  /// The set [fixture] is read in when evaluating [exerciseId]: [of], except
  /// that a dataset fixture for one of the [existingCueExercises] is
  /// held-out whatever its subject's split, because those exercises were
  /// tuned on the developer before the dataset existed (rehab24-6-plan.md
  /// section 1, module D7). The header is still checked against the split.
  static TakeSet? forExercise(PoseFixture fixture, String exerciseId) {
    final set = of(fixture);
    if (fixture.header.dataset != null &&
        existingCueExercises.contains(exerciseId)) {
      return heldOut;
    }
    return set;
  }
}

/// Exercises whose cues and rep levels were tuned on the developer's takes
/// before the dataset existed. For them every REHAB24-6 subject is held out
/// (`docs/evaluation/rehab24-6-plan.md` section 1, module D7), so they are
/// never tuned or screened on dataset fixtures.
const Set<String> existingCueExercises = {'split_squat', 'wall_slide'};

/// The REHAB24-6 subject split, by person id, as committed in
/// `docs/evaluation/rehab24-6-plan.md` section 2 (8 Dec 2026, before any
/// recording was converted). [TakeSet.of] checks every dataset fixture's
/// header against it, so a held-out subject cannot reach a tuning step
/// through a wrong header.
const Map<int, TakeSet> rehab24_6Split = {
  1: TakeSet.tuning,
  2: TakeSet.tuning,
  3: TakeSet.tuning,
  5: TakeSet.tuning,
  6: TakeSet.tuning,
  4: TakeSet.heldOut,
  7: TakeSet.heldOut,
  8: TakeSet.heldOut,
  9: TakeSet.heldOut,
  10: TakeSet.heldOut,
};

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

  /// 1-based rep number: the script position, which equals the app count
  /// for an [TakeObservation.aligned] take, or for a dataset fixture the
  /// position in its labelled reps (the script mirrors them).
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
    this.subject = '',
    required this.expectedReps,
    required this.countedReps,
    required List<RepObservation> reps,
    required this.excludedReps,
    this.matching,
    List<double?> extraStatistics = const [],
  }) : reps = List.unmodifiable(reps),
       extraStatistics = List.unmodifiable(extraStatistics);

  final String name;
  final TakeSet? set;

  /// The fixture's subject (`developer`, or e.g. `rehab24-6:4`).
  final String subject;

  /// Scripted reps, or a dataset fixture's labelled reps.
  final int expectedReps;
  final int countedReps;

  /// Empty when the take is not [aligned]. For a dataset fixture, only the
  /// labelled reps matched to an app rep ([matching]).
  final List<RepObservation> reps;

  /// Reps left out by a [RepRelabel].
  final int excludedReps;

  /// For a dataset fixture, how the app's reps matched the labelled reps by
  /// time ([matchReps]); `null` for the developer's takes.
  final RepMatching? matching;

  /// For a dataset fixture, the rule's statistic on each extra app rep
  /// ([UnmatchedAppRep.extra]): a cue there is a cue on no labelled rep.
  final List<double?> extraStatistics;

  /// Whether this take's reps are used. The developer's takes are matched
  /// by position, which needs the app to have counted exactly the scripted
  /// number. Dataset fixtures are matched by time and are used unless
  /// matching failed ([RepMatching.failed]). A take that is not used is
  /// reported and left out of the agreement figures rather than guessed at.
  bool get aligned => switch (matching) {
    final m? => !m.failed,
    null => countedReps == expectedReps,
  };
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
}) => [
  for (final r in ruleRepStatistics(
    exercise: exercise,
    rule: rule,
    fixture: fixture,
    nearSide: nearSide,
    minDuration: minDuration,
  ))
    r.statistic,
];

/// [ruleStatistics] with each counted rep's span ([AppRep]), for matching
/// the app's reps to a dataset's labelled reps by time (sprint module D5).
List<({AppRep rep, double? statistic})> ruleRepStatistics({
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
  final stats = <({AppRep rep, double? statistic})>[];
  final spans = RepSpanTracker();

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
    if (spans.add(r) case final rep?) {
      stats.add((
        rep: rep,
        statistic: rule.evaluation == RuleEvaluation.frame ? best : extreme,
      ));
      extreme = null;
      best = null;
    }
  }
  return stats;
}

/// Builds a [TakeObservation] for [rule] on [fixture].
///
/// The developer's takes take each rep's label from the script, by
/// position. A dataset fixture (one with labelled reps,
/// [FixtureLabels.reps]) is matched by time ([matchReps]); its incorrect
/// reps are the positives (D50(d)) and get [targetFault] as their label, its
/// correct reps get none. [targetFault] is required for a dataset fixture.
/// [relabel] rep numbers are script positions, which for a dataset fixture
/// are positions in its labelled reps.
TakeObservation observeTake({
  required String name,
  required ExerciseDefinition exercise,
  required FormRule rule,
  required PoseFixture fixture,
  Side? nearSide,
  Duration? minDuration,
  RepRelabel? relabel,
  String? targetFault,
}) {
  if (fixture.header.exercise != exercise.id) {
    throw ArgumentError(
      '$name is a ${fixture.header.exercise} take, not ${exercise.id}',
    );
  }
  final stats = ruleRepStatistics(
    exercise: exercise,
    rule: rule,
    fixture: fixture,
    nearSide: nearSide,
    minDuration: minDuration,
  );
  final faults = fixture.labels.script.repFaults;
  if (relabel != null) {
    for (final n in [...relabel.exclude, ...relabel.relabel.keys]) {
      if (n > faults.length) {
        throw ArgumentError('$name: relabel names rep $n of ${faults.length}');
      }
    }
  }
  final labelled = fixture.labels.reps;
  final isDataset = labelled.isNotEmpty || fixture.header.dataset != null;
  if (isDataset && relabel != null) {
    throw ArgumentError(
      '$name: relabel sidecars are not supported on dataset fixtures (their '
      'positions would not be the dataset\'s repetition numbers)',
    );
  }
  if (isDataset && targetFault == null) {
    throw ArgumentError(
      '$name is a dataset fixture: give the target fault its incorrect reps '
      'stand for',
    );
  }
  final matching = isDataset
      ? matchReps(
          [for (final s in stats) s.rep],
          labelled,
          excluded: fixture.header.dataset?.excludedReps ?? const [],
        )
      : null;

  // Script position (0-based) → index into stats, for the reps that count.
  final Map<int, int> used = switch (matching) {
    final m? => m.failed ? const {} : m.pairs,
    null when stats.length == faults.length => {
      for (var i = 0; i < stats.length; i++) i: i,
    },
    null => const {},
  };
  String? label(int i) => matching == null
      ? faults[i]
      : labelled[i].correct
      ? null
      : targetFault;

  final reps = <RepObservation>[];
  var excluded = 0;
  for (final i in used.keys.toList()..sort()) {
    final n = i + 1;
    if (relabel?.exclude.contains(n) ?? false) {
      excluded++;
      continue;
    }
    final fault = (relabel?.relabel.containsKey(n) ?? false)
        ? relabel!.relabel[n]
        : label(i);
    reps.add(
      RepObservation(
        number: n,
        fault: fault,
        statistic: stats[used[i]!].statistic,
      ),
    );
  }
  return TakeObservation(
    name: name,
    set: TakeSet.forExercise(fixture, exercise.id),
    subject: fixture.header.subject,
    expectedReps: faults.length,
    countedReps: stats.length,
    reps: reps,
    excludedReps: excluded,
    matching: matching,
    extraStatistics: [
      if (matching != null && !matching.failed)
        for (final MapEntry(:key, :value) in matching.unmatchedApp.entries)
          if (value == UnmatchedAppRep.extra) stats[key].statistic,
    ],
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
