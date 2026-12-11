import 'movement.dart';
import 'target_guide.dart';

/// Turns the per-frame [TargetGuide.reached] into a once-per-rep hit for
/// target mode (D61): the first frame of a rep where the good-rep target is
/// reached. The live screen shows a short burst on a hit; nothing is
/// counted, graded or stored from it, and it never changes counting, cues
/// or a dose.
///
/// A rep is in progress while the rep counter is [MovementPhase.descending],
/// [MovementPhase.bottom] or [MovementPhase.ascending]. The tracker is armed
/// again whenever the counter is at the top or waiting for it: when a rep
/// completes, when a movement that did not get far enough returns to the
/// top, and after a pause (the counter waits for the top again,
/// [CoachingSession.breakContinuity]). So a rep that reaches the target,
/// comes up part of the way and goes back down is one hit, and a frame that
/// is reached before the start position has been seen is none.
///
/// There is never a hit without a guide: a hold ([MovementPhase.holding],
/// no [goodRepTarget]), a side with no camera coaching (no session at all),
/// or a frame where the guide cannot be measured.
final class TargetHitTracker {
  bool _armed = false;

  /// Takes this frame's [guide] (as drawn) and the rep counter's [phase]
  /// after the same frame. Returns `true` on the frame that hits.
  bool update(TargetGuide? guide, MovementPhase phase) {
    switch (phase) {
      case MovementPhase.waiting || MovementPhase.top:
        _armed = true;
        return false;
      case MovementPhase.holding:
        _armed = false;
        return false;
      case MovementPhase.descending ||
          MovementPhase.bottom ||
          MovementPhase.ascending:
        if (!_armed || guide == null || !guide.reached) return false;
        _armed = false;
        return true;
    }
  }
}
