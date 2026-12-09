import '../coaching/exercise.dart';
import '../coaching/measurement.dart' show Side;
import '../history/history_records.dart';
import 'dose.dart';

/// How the sides of one set are done (D29, D53, R6): which sides the
/// camera coaches, in order, and which side, if any, the user does at their
/// own pace and reports.
///
/// - Not per side: no sides; the set is coached once.
/// - Per side, one coached side (the split squat today): the left side is
///   coached, then the right side is self-paced (D29).
/// - Per side, both coached (`"coachedSides": ["left", "right"]`): the
///   left side is coached, then, after a change-over, the right side.
///
/// A set reaches its target only when every coached side reaches the
/// dose's reps or hold time and a self-paced side was reported done.
final class SetSides {
  SetSides._(List<Side> coached, this.selfPaced)
    : coached = List.unmodifiable(coached);

  /// The sides of [exercise], a per-side exercise when [perSide] (the
  /// catalogue's `perSide`). Throws [ArgumentError] if the exercise names
  /// its coached sides but is not per side: the data disagree.
  factory SetSides.of(ExerciseDefinition exercise, {required bool perSide}) {
    if (!perSide) {
      if (exercise.declaresCoachedSides) {
        throw ArgumentError.value(
          perSide,
          'perSide',
          '${exercise.id} names its coached sides but is not per side',
        );
      }
      return SetSides._(const [], null);
    }
    final coached = exercise.coachedSides;
    return SetSides._(
      coached,
      coached.length == 1 ? coached.single.other : null,
    );
  }

  /// The sides the camera coaches, in order. Empty when the exercise is
  /// not per side. Unmodifiable.
  final List<Side> coached;

  /// The side done at the user's own pace and reported Done or Skip (D29),
  /// or null.
  final Side? selfPaced;

  bool get perSide => coached.isNotEmpty;

  /// The side coached first, or null when the exercise is not per side.
  Side? get first => coached.firstOrNull;

  /// The side to coach once [side] has ended, or null when [side] was the
  /// last coached side (or is not coached at all).
  Side? after(Side side) {
    final i = coached.indexOf(side);
    return i < 0 || i + 1 >= coached.length ? null : coached[i + 1];
  }

  /// Whether [set] reached [dose]'s target: every coached side reached
  /// the reps or hold time (a side not yet done has not), and a self-paced
  /// side was reported done. Not per side: the set itself reached it.
  bool reachedTarget(CompletedSet set, Dose dose) {
    if (!perSide) return _reached(set, dose);
    final bySide = {
      for (final s in [set, ?set.secondSide]) ?s.coachedSide: s,
    };
    for (final side in coached) {
      final done = bySide[side];
      if (done == null || !_reached(done, dose)) return false;
    }
    if (selfPaced != null && !(set.selfReported?.done ?? false)) return false;
    return true;
  }

  static bool _reached(CompletedSet side, Dose dose) => switch (dose) {
    Dose(:final holdSeconds?) => side.held.inSeconds >= holdSeconds,
    Dose(:final reps) => side.reps.length >= (reps ?? 0),
  };
}
