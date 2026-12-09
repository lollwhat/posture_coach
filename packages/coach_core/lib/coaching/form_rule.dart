import '../pose/joint.dart';
import 'json_read.dart';
import 'measurement.dart';
import 'movement.dart';

/// How a form rule reads its measurement.
enum RuleEvaluation {
  /// Every frame in an active phase; fires once the condition has held for
  /// [FormRule.minDuration] (FC-3).
  frame,

  /// Once per rep, on completion: the lowest value seen in active phases
  /// during the rep (e.g. how far a knee bent, for depth).
  repMinimum,

  /// Once per rep, on completion: the highest value seen in active phases
  /// during the rep (e.g. how high the wrists got, for range).
  repMaximum;

  /// Throws [FormatException] for an unknown name.
  static RuleEvaluation fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown rule evaluation "$name"'));
}

/// A point to highlight when a rule fires (FC-4).
final class HighlightPoint {
  const HighlightPoint(this.point, this.side);

  final BodyPoint point;
  final SideSelector side;

  /// The joints to highlight; both sides for [SideSelector.mean].
  Set<Joint> joints(MeasureContext context) {
    final s = context.resolve(side);
    return {
      for (final side in s == null ? Side.values : [s]) point.joint(side),
    };
  }
}

/// One form rule (D12, section 7.4): a deterministic condition on a
/// measurement that flags a form error.
///
/// A rule with no [threshold], or with status
/// [ThresholdStatus.notMeasurableInView], is **disabled**: it never fires.
/// Thresholds are never guessed; they stay `null` until the developer's
/// baseline or cited literature sets them (D21).
final class FormRule {
  FormRule({
    required this.id,
    required this.evaluation,
    required Set<MovementPhase> activePhases,
    required this.measurement,
    required this.comparison,
    required this.threshold,
    required this.minDuration,
    required this.coolDown,
    required this.priority,
    required this.cueId,
    this.repeatCueId,
    this.confirmCueId,
    required List<HighlightPoint> highlight,
    required this.status,
    required this.source,
  }) : activePhases = Set.unmodifiable(activePhases),
       highlight = List.unmodifiable(highlight) {
    if (this.activePhases.isEmpty) {
      throw FormatException('Rule $id: "activePhases" is empty');
    }
    if (threshold case final t? when !t.isFinite) {
      throw FormatException('Rule $id: threshold must be finite');
    }
    if (enabled) {
      if (evaluation == RuleEvaluation.frame && minDuration == null) {
        throw FormatException(
          'Rule $id: an enabled frame rule needs a minimum duration',
        );
      }
    }
    for (final d in [minDuration, coolDown]) {
      if (d != null && d < Duration.zero) {
        throw FormatException('Rule $id: durations must be >= 0');
      }
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory FormRule.fromJson(Map<String, Object?> json) {
    final id = readString(json, 'id', 'Rule');
    final t = 'Rule $id';
    Duration? ms(String key) => switch (readOptionalDouble(json, key, t)) {
      null => null,
      final v => Duration(microseconds: (v * 1000).round()),
    };
    return FormRule(
      id: id,
      evaluation: RuleEvaluation.fromName(readString(json, 'evaluation', t)),
      activePhases: {
        for (final p in readList(json, 'activePhases', t))
          MovementPhase.fromName(_string(p, t)),
      },
      measurement: Measurement.fromJson(readMap(json, 'measurement', t)),
      comparison: Comparison.fromName(readString(json, 'comparison', t)),
      threshold: readOptionalDouble(json, 'threshold', t),
      minDuration: ms('minDurationMs'),
      coolDown: ms('coolDownMs'),
      priority: switch (json['priority']) {
        final int v => v,
        _ => throw FormatException('$t: "priority" must be an int'),
      },
      cueId: readString(json, 'cue', t),
      repeatCueId: _optionalString(json, 'repeatCue', t),
      confirmCueId: _optionalString(json, 'confirmCue', t),
      highlight: [
        for (final h in readList(json, 'highlight', t))
          switch (h) {
            final Map<String, Object?> m => HighlightPoint(
              BodyPoint.fromName(readString(m, 'point', t)),
              SideSelector.fromName(readString(m, 'side', t)),
            ),
            _ => throw FormatException('$t: highlight entries must be maps'),
          },
      ],
      status: ThresholdStatus.fromName(readString(json, 'status', t)),
      source: readString(json, 'source', t),
    );
  }

  /// Stable identifier, recorded in per-rep flags (FC-7).
  final String id;
  final RuleEvaluation evaluation;

  /// Phases in which the rule reads frames.
  final Set<MovementPhase> activePhases;
  final Measurement measurement;

  /// The rule fires when `comparison.test(value, threshold)`.
  final Comparison comparison;

  /// `null` until sourced; the rule is disabled meanwhile.
  final double? threshold;

  /// How long a frame rule's condition must hold before it fires (FC-3).
  final Duration? minDuration;

  /// Minimum time between two cues from this rule (FC-5). Used only where
  /// cues are timed ([CueMode.timed], hold exercises), which require it; rep
  /// exercises pace cues by rep instead (D34).
  final Duration? coolDown;

  /// Lower is more important; only the most important due cue is given.
  final int priority;

  /// Key into the exercise's cue texts: the correction, spoken the first
  /// time the fault is seen (D34).
  final String cueId;

  /// The shorter correction for the same fault on each further rep in a row
  /// (D34, D38); [cueId] is repeated when absent.
  final String? repeatCueId;

  /// Spoken once on the rep after a correction if the fault is gone (D34);
  /// nothing is said when absent.
  final String? confirmCueId;

  /// Every cue key this rule uses.
  Set<String> get cueIds => {cueId, ?repeatCueId, ?confirmCueId};

  /// Joints to highlight when the rule fires (FC-4).
  final List<HighlightPoint> highlight;

  final ThresholdStatus status;

  /// Where the threshold came from, or why it is missing.
  final String source;

  bool get enabled =>
      threshold != null && status != ThresholdStatus.notMeasurableInView;

  /// Whether the rule reads near or far sides, which only a side view has.
  bool get usesNearOrFar =>
      measurement.usesNearOrFar ||
      highlight.any(
        (h) => h.side == SideSelector.near || h.side == SideSelector.far,
      );

  /// Whether the rule reads the coached or uncoached side (R6).
  bool get usesCoachedSide =>
      measurement.usesCoachedSide ||
      highlight.any((h) => h.side.isCoachedOrNot);
}

String? _optionalString(Map<String, Object?> json, String key, String t) =>
    switch (json[key]) {
      null => null,
      final String s => s,
      _ => throw FormatException('$t: "$key" must be a string'),
    };

String _string(Object? v, String type) => switch (v) {
  final String s => s,
  _ => throw FormatException('$type: expected a string, got $v'),
};
