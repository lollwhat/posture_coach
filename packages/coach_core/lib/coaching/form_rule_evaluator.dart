import '../pose/joint.dart';
import '../pose/pose_frame.dart';
import 'form_rule.dart';
import 'measurement.dart';
import 'movement.dart';

/// What a [Cue] is saying (D34).
enum CueKind {
  /// The first correction for a fault: attention word, problem, fix.
  correction,

  /// The same fault again on the very next rep: the shorter form.
  repeat,

  /// The rep after a correction no longer has the fault.
  confirm,
}

/// When cues are given.
enum CueMode {
  /// Rep exercises (D34): decided once per rep, when it completes. A faulty
  /// rep gets its correction straight away; the same fault on the next rep
  /// gets the repeat form, up to [FormRuleEvaluator.maxConsecutive] reps in
  /// a row, after which that rule stays quiet for the rest of the set; the
  /// rep after a correction gets the confirmation if the fault is gone.
  perRep,

  /// Hold exercises: a frame rule cues as soon as it fires, spaced by its
  /// cool-down and the cue gap (FC-5).
  timed,
}

/// A cue to show and speak (FC-4, D34).
final class Cue {
  const Cue({
    required this.ruleId,
    required this.cueId,
    required this.text,
    required this.highlight,
    required this.at,
    this.kind = CueKind.correction,
  });

  final String ruleId;
  final String cueId;
  final CueKind kind;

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
/// FC-7) and decides the cues ([mode]).
///
/// Flagging, which is what history and evaluation read, is the same in
/// both modes. The rest of this comment describes [CueMode.timed]; for
/// [CueMode.perRep] see that value.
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
///   top between reps go to the next rep, and so do the frames of a cycle
///   the rep counter did not count (a descent that turned back, or one that
///   moved less than `RepCycle.minExcursion`).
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
    this.mode = CueMode.timed,
    this.maxConsecutive = 3,
  }) : rules = List.unmodifiable(rules.where((r) => r.enabled)),
       cueTexts = Map.unmodifiable(cueTexts) {
    if (maxConsecutive < 1) {
      throw ArgumentError.value(
        maxConsecutive,
        'maxConsecutive',
        'must be >= 1',
      );
    }
    for (final r in this.rules) {
      for (final cue in r.cueIds) {
        if (!this.cueTexts.containsKey(cue)) {
          throw ArgumentError('Rule ${r.id}: no text for cue "$cue"');
        }
      }
      if (mode == CueMode.timed && r.coolDown == null) {
        throw ArgumentError('Rule ${r.id}: timed cues need a cool-down');
      }
    }
  }

  /// The enabled rules, in data order.
  final List<FormRule> rules;
  final Map<String, String> cueTexts;
  final MeasureContext context;

  /// [CueMode.timed] only: minimum time between any two cues, so cues
  /// never overlap. Set it to about the spoken length of a cue. Zero leaves
  /// spacing to the speech layer.
  final Duration cueGap;

  final CueMode mode;

  /// [CueMode.perRep] only: how many reps in a row one rule may be
  /// corrected before it stays quiet for the rest of the set. A design
  /// choice, not a clinical figure (D34; `docs/content/cue-wording-research.md`
  /// rule 8), provisional until user testing.
  final int maxConsecutive;

  final Map<String, Duration> _violatingSince = {};
  final Map<String, Duration> _lastCued = {};
  final Map<String, double> _extreme = {};
  final Set<String> _firedThisRep = {};

  /// Rules that measured at least one active frame in the rep in progress.
  final Set<String> _measuredThisRep = {};
  Duration? _lastCue;

  // CueMode.perRep: the rule corrected on the previous rep, how many reps
  // in a row it has been corrected, and rules quiet for the rest of the set.
  FormRule? _corrected;
  int _streak = 0;
  final Set<String> _quiet = {};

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
      if (value != null) _measuredThisRep.add(r.id);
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
    Cue? cue;
    if (repCompleted) {
      flags = [
        for (final r in rules)
          if (_firedThisRep.contains(r.id)) r.id,
      ];
      if (mode == CueMode.perRep) {
        cue = _repCue(flags.toSet(), _measuredThisRep, at);
      }
      _firedThisRep.clear();
      _measuredThisRep.clear();
      _extreme.clear();
    }
    if (mode == CueMode.timed) cue = _pickCue(due, at);
    return FormUpdate(cue: cue, repFlags: flags);
  }

  /// The D34 cue for a rep that just completed with [flagged] rules, of
  /// which [measured] could measure at least one frame.
  Cue? _repCue(Set<String> flagged, Set<String> measured, Duration at) {
    final previous = _corrected;
    final candidates = rules.where((r) => flagged.contains(r.id)).toList()
      ..sort((a, b) => a.priority.compareTo(b.priority));
    for (final r in candidates) {
      if (_quiet.contains(r.id)) continue;
      final streak = identical(r, previous) ? _streak + 1 : 1;
      if (streak > maxConsecutive) {
        _quiet.add(r.id);
        continue;
      }
      _corrected = r;
      _streak = streak;
      final repeat = streak > 1;
      return _cue(
        r,
        repeat ? (r.repeatCueId ?? r.cueId) : r.cueId,
        repeat ? CueKind.repeat : CueKind.correction,
        at,
      );
    }
    _corrected = null;
    _streak = 0;
    // Confirm only a fix the rule actually saw (an unmeasurable rep is not
    // a fixed one), and never on a rep with any fault, even a quiet one.
    if (previous != null &&
        flagged.isEmpty &&
        measured.contains(previous.id) &&
        previous.confirmCueId != null) {
      return _cue(previous, previous.confirmCueId!, CueKind.confirm, at);
    }
    return null;
  }

  Cue _cue(FormRule r, String cueId, CueKind kind, Duration at) => Cue(
    ruleId: r.id,
    cueId: cueId,
    kind: kind,
    text: cueTexts[cueId]!,
    highlight: kind == CueKind.confirm
        ? const {}
        : {for (final h in r.highlight) ...h.joints(context)},
    at: at,
  );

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
  /// for a break in the frame stream (PP-5). Cool-downs and rules quiet for
  /// the set are kept, so a pause never brings a cue back sooner; the next
  /// rep is not treated as following a correction.
  void breakContinuity() {
    _violatingSince.clear();
    _extreme.clear();
    _firedThisRep.clear();
    _measuredThisRep.clear();
    _corrected = null;
    _streak = 0;
  }

  /// Forgets all timing and per-rep state, including rules quiet for the
  /// set. (The app builds a new session per set, so this is for callers
  /// that reuse one evaluator.)
  void reset() {
    _violatingSince.clear();
    _lastCued.clear();
    _extreme.clear();
    _firedThisRep.clear();
    _measuredThisRep.clear();
    _lastCue = null;
    _corrected = null;
    _streak = 0;
    _quiet.clear();
  }
}
