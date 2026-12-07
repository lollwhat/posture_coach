import '../coaching/exercise.dart';
import '../coaching/measurement.dart' show MeasureContext, Side;
import '../coaching/movement.dart';
import 'demonstration_clip.dart';
import 'demonstration_playback.dart';

/// Which frame of [clip] the still pose figure shows (U1, D54).
///
/// The clip's own [DemonstrationClip.figureFrame] when it names one.
/// Otherwise, for a rep exercise, the frame where [exercise]'s rep driver
/// is furthest from its top level towards the bottom (the deepest point of
/// the rep), measured as live coaching measures it; the first such frame
/// on a tie. A side view is measured on the exercise's setup near side.
///
/// Falls back to the clip's middle frame for a hold exercise, a side view
/// whose setup names no near side, or a clip on which the driver cannot be
/// measured in any frame.
///
/// A display choice, not a threshold: the frame only picks a picture.
int figureFrameIndex(DemonstrationClip clip, ExerciseDefinition exercise) {
  if (clip.figureFrame case final f?) return f;
  final movement = exercise.movement;
  final nearSide = exercise.setup.nearSide;
  if (movement is! RepCycle || (exercise.needsNearSide && nearSide == null)) {
    return clip.middleFrameIndex;
  }
  final context = MeasureContext(
    view: exercise.cameraView,
    nearSide: exercise.needsNearSide ? nearSide : null,
  );
  int? best;
  var furthest = double.negativeInfinity;
  for (final (i, frame) in clip.frames.indexed) {
    final pose = frame.toPoseFrame(
      imageWidth: clip.imageWidth,
      imageHeight: clip.imageHeight,
    );
    final value = movement.driver.measure(pose, context);
    if (value == null) continue;
    final fromTop = movement.direction == Direction.decreasing
        ? movement.topLevel - value
        : value - movement.topLevel;
    if (fromTop > furthest) {
      furthest = fromTop;
      best = i;
    }
  }
  return best ?? clip.middleFrameIndex;
}

/// The user's anatomical side drawn grey in the pose figure: the far side
/// of a side-view exercise (the side away from the phone at setup), or
/// `null` for a front view, where neither side is further away.
Side? figureFarSide(ExerciseDefinition exercise) =>
    exercise.needsNearSide ? exercise.setup.nearSide?.other : null;
