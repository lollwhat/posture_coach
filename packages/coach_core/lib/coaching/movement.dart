import 'json_read.dart';
import 'measurement.dart';

/// Where the person is in the movement (D12).
///
/// A rep is one pass top → descending → bottom → ascending → top. "Top" is
/// the start position and "bottom" the far end of the movement, whichever
/// way the driver moves: for a wall slide, top is arms low and bottom is
/// arms raised. Hold exercises use [waiting] and [holding] only.
enum MovementPhase {
  /// Before the start position has been seen, or (holds) out of position.
  waiting,
  top,
  descending,
  bottom,
  ascending,
  holding;

  /// Throws [FormatException] for an unknown name.
  static MovementPhase fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown movement phase "$name"'));
}

/// Review state of a threshold or level in exercise data (D12).
enum ThresholdStatus {
  /// Set from the developer's baseline or cited literature (D21).
  provisional,

  /// Confirmed by physiotherapist review. Not reachable in v1 (D21); kept
  /// for future work.
  reviewed,

  /// The thing cannot be measured from this camera view; the rule stays
  /// disabled whatever its threshold.
  notMeasurableInView;

  static const _names = {
    'provisional': provisional,
    'reviewed': reviewed,
    'not_measurable_in_view': notMeasurableInView,
  };

  /// Throws [FormatException] for an unknown name.
  static ThresholdStatus fromName(String name) =>
      _names[name] ?? (throw FormatException('Unknown status "$name"'));
}

/// A comparison of a measured value against a threshold.
enum Comparison {
  lessThan,
  greaterThan;

  bool test(double value, double threshold) => switch (this) {
    lessThan => value < threshold,
    greaterThan => value > threshold,
  };

  /// Throws [FormatException] for an unknown name.
  static Comparison fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown comparison "$name"'));
}

/// Which way the driver moves from top to bottom.
enum Direction {
  increasing,
  decreasing;

  /// Throws [FormatException] for an unknown name.
  static Direction fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown direction "$name"'));
}

/// How an exercise's reps or hold are detected from one driver measurement.
///
/// The levels here only decide **when** a rep or hold happened, never
/// whether it was correct (D12). They are engineering settings with a
/// [status] and a [source].
sealed class MovementDefinition {
  const MovementDefinition({
    required this.driver,
    required this.status,
    required this.source,
  });

  /// Throws [FormatException] if [json] is malformed.
  factory MovementDefinition.fromJson(Map<String, Object?> json) {
    final driver = Measurement.fromJson(readMap(json, 'driver', 'movement'));
    final status = ThresholdStatus.fromName(
      readString(json, 'status', 'movement'),
    );
    if (status == ThresholdStatus.notMeasurableInView) {
      throw const FormatException(
        'movement: a driver must be measurable in its view',
      );
    }
    final source = readString(json, 'source', 'movement');
    return switch (readString(json, 'type', 'movement')) {
      'reps' => RepCycle(
        driver: driver,
        direction: Direction.fromName(
          readString(json, 'direction', 'movement'),
        ),
        topLevel: readDouble(json, 'topLevel', 'movement'),
        bottomLevel: readDouble(json, 'bottomLevel', 'movement'),
        minExcursion: readOptionalDouble(json, 'minExcursion', 'movement'),
        status: status,
        source: source,
      ),
      'hold' => HoldDefinition(
        driver: driver,
        comparison: Comparison.fromName(
          readString(json, 'inPositionWhen', 'movement'),
        ),
        level: readDouble(json, 'level', 'movement'),
        status: status,
        source: source,
      ),
      final t => throw FormatException('movement: unknown type "$t"'),
    };
  }

  /// The one measurement the movement follows.
  final Measurement driver;
  final ThresholdStatus status;

  /// Where the levels came from, e.g. "Increment 1 baseline fixtures, 26 Oct
  /// 2026, developer only".
  final String source;
}

/// A rep exercise: top → descending → bottom → ascending → top, with
/// hysteresis between [topLevel] and [bottomLevel].
final class RepCycle extends MovementDefinition {
  RepCycle({
    required super.driver,
    required this.direction,
    required this.topLevel,
    required this.bottomLevel,
    this.minExcursion,
    required super.status,
    required super.source,
  }) {
    if (minExcursion case final e? when !(e > 0 && e.isFinite)) {
      throw FormatException('reps: minExcursion must be positive, was $e');
    }
    final gapOk = direction == Direction.decreasing
        ? topLevel > bottomLevel
        : topLevel < bottomLevel;
    if (!gapOk || !topLevel.isFinite || !bottomLevel.isFinite) {
      throw FormatException(
        'reps: with a ${direction.name} driver, topLevel ($topLevel) must be '
        '${direction == Direction.decreasing ? 'above' : 'below'} '
        'bottomLevel ($bottomLevel)',
      );
    }
  }

  final Direction direction;

  /// At or past this level (towards the start) the person is at the top.
  final double topLevel;

  /// At or past this level (towards the far end) the person is at the
  /// bottom.
  final double bottomLevel;

  /// The smallest movement a rep may have, each way, in driver units, or
  /// `null` for no minimum (D12). Down: from the peak of the top phase the
  /// rep left (its furthest-towards-start value) to the rep's deepest
  /// value. Up: from that deepest value back towards the start.
  ///
  /// A rep that moved too little down is not counted when it gets back to
  /// the top. One that moved enough down is counted on the first frame at
  /// the top that has also come back up by this much, which can be a few
  /// frames after reaching the top level; if the driver leaves the top
  /// again first, it is not counted. Either way the counter is at the top.
  /// So jitter across both levels, and a lowering into a held position,
  /// are not reps. Rep detection only, never a form threshold.
  final double? minExcursion;
}

/// A hold exercise: a timer runs while the driver is in position.
final class HoldDefinition extends MovementDefinition {
  HoldDefinition({
    required super.driver,
    required this.comparison,
    required this.level,
    required super.status,
    required super.source,
  }) {
    if (!level.isFinite) {
      throw FormatException('hold: level must be finite, was $level');
    }
  }

  /// In position while `comparison.test(driver, level)`.
  final Comparison comparison;
  final double level;
}

/// Counts reps from driver values (D12, FC-6).
///
/// Starts in [MovementPhase.waiting] until the driver first reaches the top,
/// so starting mid-movement never counts a partial rep. Jitter around one
/// level only moves between neighbouring phases (top ↔ descending, bottom ↔
/// ascending); a rep needs the driver to cross both levels. A descent that
/// returns to the top without reaching the bottom is not a rep, and nor is
/// one that moves less than [RepCycle.minExcursion] either way. `null` (not
/// measurable) leaves the phase unchanged.
final class RepCounter {
  RepCounter(this.definition);

  final RepCycle definition;

  MovementPhase get phase => _phase;
  MovementPhase _phase = MovementPhase.waiting;

  int get count => _count;
  int _count = 0;

  /// In progress units (growing from top to bottom): the furthest-towards-
  /// start value of the current top phase, the furthest-towards-end value
  /// since leaving it, and the deepest value of a rep that is back at the
  /// top but has not yet come back up by [RepCycle.minExcursion].
  double? _topPeak, _deepest, _pending;

  /// Advances with the next driver value. Returns `true` when this value
  /// completes a rep.
  bool update(double? value) {
    if (value == null) return false;
    final d = definition;
    // Map to "progress" that grows from top to bottom.
    final sign = d.direction == Direction.increasing ? 1 : -1;
    final p = sign * value,
        top = sign * d.topLevel,
        bottom = sign * d.bottomLevel;
    final atTop = p <= top, atBottom = p >= bottom;
    if (!atTop && _deepest != null && p > _deepest!) _deepest = p;
    switch (_phase) {
      case MovementPhase.waiting:
        if (atTop) {
          _phase = MovementPhase.top;
          _topPeak = p;
        }
      case MovementPhase.top:
        if (atTop) {
          if (p < _topPeak!) _topPeak = p;
          if (_pending case final deepest?
              when deepest - p >= definition.minExcursion!) {
            _pending = null;
            _count++;
            return true;
          }
        } else {
          _pending = null;
          _deepest = p;
          _phase = atBottom ? MovementPhase.bottom : MovementPhase.descending;
        }
      case MovementPhase.descending:
        if (atBottom) {
          _phase = MovementPhase.bottom;
        } else if (atTop) {
          _phase = MovementPhase.top;
          _topPeak = p;
        }
      case MovementPhase.bottom:
        if (atTop) return _complete(p);
        if (!atBottom) _phase = MovementPhase.ascending;
      case MovementPhase.ascending:
        if (atTop) return _complete(p);
        if (atBottom) _phase = MovementPhase.bottom;
      case MovementPhase.holding:
        throw StateError('RepCounter is never holding');
    }
    return false;
  }

  /// The driver is back at the top ([p]) after reaching the bottom.
  bool _complete(double p) {
    _phase = MovementPhase.top;
    final peak = _topPeak!, deepest = _deepest!;
    _topPeak = p;
    _deepest = null;
    if (definition.minExcursion case final e?) {
      if (deepest - peak < e) return false; // too little down
      if (deepest - p < e) {
        _pending = deepest; // not yet back up enough
        return false;
      }
    }
    _count++;
    return true;
  }

  /// Forgets the rep in progress but keeps the count, for a break in the
  /// frame stream (PP-5): the next rep must start from the top again, so a
  /// movement the counter did not see is never completed as a rep.
  void breakContinuity() {
    _phase = MovementPhase.waiting;
    _topPeak = _deepest = _pending = null;
  }

  void reset() {
    breakContinuity();
    _count = 0;
  }
}

/// Times a hold (FC-6): accumulates time between consecutive frames that are
/// both in position. A frame that is not measurable or out of position
/// pauses the timer; it never adds the gap.
final class HoldTimer {
  HoldTimer(this.definition);

  final HoldDefinition definition;

  MovementPhase get phase =>
      _inPositionSince == null ? MovementPhase.waiting : MovementPhase.holding;

  /// Total time in position.
  Duration get held => _held;
  Duration _held = Duration.zero;

  /// Length of the current unbroken hold, or zero when not holding.
  Duration currentHold(Duration now) =>
      _inPositionSince == null ? Duration.zero : now - _inPositionSince!;

  Duration? _inPositionSince;
  Duration? _last;

  void update(Duration at, double? value) {
    final inPosition =
        value != null && definition.comparison.test(value, definition.level);
    if (!inPosition) {
      _inPositionSince = null;
      _last = null;
      return;
    }
    if (_last case final last? when at > last) _held += at - last;
    _inPositionSince ??= at;
    _last = at;
  }

  /// Ends the current unbroken hold but keeps [held], for a break in the
  /// frame stream (PP-5): the time until the next frame is never added.
  void breakContinuity() {
    _inPositionSince = null;
    _last = null;
  }

  void reset() {
    _held = Duration.zero;
    _inPositionSince = null;
    _last = null;
  }
}
