import '../pose/joint.dart';
import '../pose/pose_frame.dart';
import 'form_rule.dart';
import 'measurement.dart';
import 'movement.dart';

/// A corrective cue to show and speak (FC-4).
final class Cue {
  const Cue({
    required this.ruleId,
    required this.cueId,
    required this.text,
    required this.highlight,
    required this.at,
  });

  final String ruleId;
  final String cueId;

  /// The words to show and speak, from the exercise data.
  final String text;

  /// Joints to highlight on the overlay.
  final Set<Joint> highlight;
  final Duration at;

  @override
  String toString() => 'Cue($ruleId at $at)';
}

/// What the evaluator decided for one frame.
final class FormUpdate {
  const FormUpdate({this.cue, this.repFlags});

  /// At most one cue per frame (FC-5), or `null`.
  final Cue? cue;

  /// Set only on a frame that completed a rep: the ids of the rules that
  /// fired during that rep, in rule order (FC-7). Empty for a clean rep.
  final List<String>? repFlags;
}

/// Evaluates an exercise's form rules frame by frame (FC-2, FC-3, FC-5,
/// FC-7).
///
/// - Only enabled rules run ([FormRule.enabled]); the others are ignored.
/// - A frame rule reads frames in its active phases and **fires** once its
///   condition has held, without a break, for its minimum duration (FC-3).
///   A frame outside the active phases, or where the measurement is not
///   measurable, breaks the run. (So frequent unmeasurable frames, as on
///   the rear-camera fixture, delay firing; tolerating short gaps is a
///   possible later change.)
/// - A rep rule ([RuleEvaluation.repMinimum] / [RuleEvaluation.repMaximum])
///   tracks the extreme value over the rep's frames in its active phases
///   and is checked once, when the rep completes. If its cue is blocked on
///   that frame (cool-down or [cueGap]), the cue is dropped, not queued;
///   the rep is still flagged.
/// - A rule that fires during a rep flags that rep (FC-7). A rep's window
///   runs from the previous rep's completion to its own, so firings at the
///   top between reps go to the next rep.
/// - Of the firing rules whose cool-down has passed, only the highest
///   priority one gives a cue, and no cue is given within [cueGap] of the
///   previous one (FC-5). A rule that keeps firing is cued again after its
///   cool-down.
final class FormRuleEvaluator {
  FormRuleEvaluator({
    required Iterable<FormRule> rules,
    required Map<String, String> cueTexts,
    required this.context,
    this.cueGap = Duration.zero,
  }) : rules = List.unmodifiable(rules.where((r) => r.enabled)),
       cueTexts = Map.unmodifiable(cueTexts) {
    for (final r in this.rules) {
      if (!this.cueTexts.containsKey(r.cueId)) {
        throw ArgumentError('Rule ${r.id}: no text for cue "${r.cueId}"');
      }
    }
  }

  /// The enabled rules, in data order.
  final List<FormRule> rules;
  final Map<String, String> cueTexts;
  final MeasureContext context;

  /// Minimum time between any two cues, so cues never overlap. Set it to
  /// about the spoken length of a cue. Zero leaves spacing to the speech
  /// layer.
  final Duration cueGap;

  final Map<String, Duration> _violatingSince = {};
  final Map<String, Duration> _lastCued = {};
  final Map<String, double> _extreme = {};
  final Set<String> _firedThisRep = {};
  Duration? _lastCue;

  /// Evaluates one frame. [frame] is the smoothed frame, or `null` if the
  /// frame is not measurable (no pose or implausible). [phase] is the phase
  /// after this frame; set [repCompleted] on the frame that completed a rep.
  FormUpdate update({
    required Duration at,
    required PoseFrame? frame,
    required MovementPhase phase,
    bool repCompleted = false,
  }) {
    final due = <FormRule>[];
    for (final r in rules) {
      final active = frame != null && r.activePhases.contains(phase);
      final value = active ? r.measurement.measure(frame, context) : null;
      switch (r.evaluation) {
        case RuleEvaluation.frame:
          if (value == null || !r.comparison.test(value, r.threshold!)) {
            _violatingSince.remove(r.id);
            continue;
          }
          final since = _violatingSince.putIfAbsent(r.id, () => at);
          if (at - since >= r.minDuration!) {
            _firedThisRep.add(r.id);
            due.add(r);
          }
        case RuleEvaluation.repMinimum || RuleEvaluation.repMaximum:
          if (value != null) {
            final old = _extreme[r.id];
            final isMin = r.evaluation == RuleEvaluation.repMinimum;
            if (old == null || (isMin ? value < old : value > old)) {
              _extreme[r.id] = value;
            }
          }
          if (repCompleted) {
            final extreme = _extreme[r.id];
            if (extreme != null && r.comparison.test(extreme, r.threshold!)) {
              _firedThisRep.add(r.id);
              due.add(r);
            }
          }
      }
    }
    List<String>? flags;
    if (repCompleted) {
      flags = [
        for (final r in rules)
          if (_firedThisRep.contains(r.id)) r.id,
      ];
      _firedThisRep.clear();
      _extreme.clear();
    }
    return FormUpdate(cue: _pickCue(due, at), repFlags: flags);
  }

  Cue? _pickCue(List<FormRule> due, Duration at) {
    if (_lastCue case final last? when at - last < cueGap) return null;
    FormRule? best;
    for (final r in due) {
      final last = _lastCued[r.id];
      if (last != null && at - last < r.coolDown!) continue;
      if (best == null || r.priority < best.priority) best = r;
    }
    if (best == null) return null;
    _lastCued[best.id] = at;
    _lastCue = at;
    return Cue(
      ruleId: best.id,
      cueId: best.cueId,
      text: cueTexts[best.cueId]!,
      highlight: {for (final h in best.highlight) ...h.joints(context)},
      at: at,
    );
  }

  /// Forgets the rep in progress (running violations, extremes and flags)
  /// for a break in the frame stream (PP-5). Cool-downs are kept, so a
  /// pause never brings a cue back sooner.
  void breakContinuity() {
    _violatingSince.clear();
    _extreme.clear();
    _firedThisRep.clear();
  }

  /// Forgets all timing and per-rep state, e.g. when a new set starts.
  void reset() {
    _violatingSince.clear();
    _lastCued.clear();
    _extreme.clear();
    _firedThisRep.clear();
    _lastCue = null;
  }
}
