import '../coaching/coaching_session.dart';
import '../coaching/exercise.dart';
import '../coaching/measurement.dart' show Side;
import '../coaching/movement.dart';
import '../coaching/target_guide.dart' show ImagePoint;
import '../fixtures/pose_fixture.dart';
import '../pose/joint.dart';
import '../pose/pose_frame.dart';
import 'demonstration_clip.dart';

/// Time kept before a demonstration rep starts and after it ends (M5,
/// developer's choice 4 Dec): a moment in the start position, then the rep,
/// then a short settle before the player loops. A display choice, not a
/// threshold.
const demonstrationPadding = Duration(milliseconds: 500);

/// Thrown when a rep cannot be used as a demonstration: the shipped
/// definition did not count it, or a form rule flagged it.
final class DemonstrationRefused implements Exception {
  const DemonstrationRefused(this.message);

  final String message;

  @override
  String toString() => 'DemonstrationRefused: $message';
}

/// Cuts rep [rep] (1-based, as [exercise] counts reps on [fixture]) into a
/// [DemonstrationClip].
///
/// Runs [exercise] over the fixture exactly as live coaching does
/// ([CoachingSession], same smoother and plausibility check; [nearSide] for
/// side views). The rep starts on the frame that last left the top phase
/// before the rep was counted (a dip below the top level and back does not
/// start it), and ends on the frame that counts it; the clip runs from [padding] before
/// the start to [padding] after the end, clipped to the fixture.
///
/// Frames hold the session's **smoothed** landmarks (developer's choice,
/// 4 Dec), only those with likelihood at least
/// [PoseFrame.defaultMinLikelihood] and finite x and y, rounded to 0.1 px.
/// A frame the session could not measure (no pose, or a side view that
/// failed the plausibility check), or with no landmark left, is left out;
/// the player holds the previous frame through the gap.
///
/// Throws [DemonstrationRefused] if the definition counted fewer than [rep]
/// reps or flagged rep [rep] with any form rule. Throws [ArgumentError] for
/// a hold exercise, a fixture of another exercise, [rep] below 1, a side
/// view without [nearSide], or a front view with one.
DemonstrationClip makeDemonstration({
  required ExerciseDefinition exercise,
  required PoseFixture fixture,
  required String sourceFixture,
  required int rep,
  Side? nearSide,
  Duration padding = demonstrationPadding,
}) {
  if (exercise.movement is! RepCycle) {
    throw ArgumentError.value(
      exercise.id,
      'exercise',
      'is a hold; demonstrations are cut from reps',
    );
  }
  if (fixture.header.exercise != exercise.id) {
    throw ArgumentError.value(
      fixture.header.exercise,
      'fixture',
      'records ${fixture.header.exercise}, not ${exercise.id}',
    );
  }
  if (rep < 1) throw ArgumentError.value(rep, 'rep', 'must be 1 or more');
  if (exercise.needsNearSide != (nearSide != null)) {
    throw ArgumentError.value(
      nearSide,
      'nearSide',
      exercise.needsNearSide
          ? '${exercise.id} is a side view and needs the near side'
          : '${exercise.id} is a front view and takes no near side',
    );
  }

  final session = CoachingSession(exercise: exercise, nearSide: nearSide);
  final measured = <(Duration, PoseFrame)>[];
  var previous = MovementPhase.waiting;
  Duration? leftTop;
  Duration? start;
  RepResult? found;
  for (final raw in fixture.frames) {
    final r = session.addFrame(raw);
    if (r.smoothed case final s?) measured.add((r.timestamp, s));
    if (previous == MovementPhase.top && r.phase != MovementPhase.top) {
      leftTop = r.timestamp;
    }
    previous = r.phase;
    if (r.completedRep case final done? when done.number == rep) {
      found = done;
      start = leftTop;
    }
  }
  if (found == null || start == null) {
    throw DemonstrationRefused(
      '${exercise.id} counted ${session.repCount} reps on $sourceFixture, '
      'so there is no rep $rep',
    );
  }
  if (found.flagged) {
    throw DemonstrationRefused(
      'rep $rep on $sourceFixture was flagged by ${found.flaggedRules.join(', ')}; '
      'a demonstration needs a rep with no form cue',
    );
  }

  final from = start - padding;
  final to = found.completedAt + padding;
  final frames = <DemonstrationFrame>[];
  Duration? origin;
  for (final (t, smoothed) in measured) {
    if (t < from || t > to) continue;
    final points = <Joint, ImagePoint>{
      for (final joint in Joint.values)
        if (smoothed.landmark(joint) case final l?)
          joint: ImagePoint(_round(l.x), _round(l.y)),
    };
    if (points.isEmpty) continue;
    origin ??= t;
    frames.add(DemonstrationFrame(time: t - origin, points: points));
  }

  return DemonstrationClip(
    exercise: exercise.id,
    cameraView: exercise.cameraView,
    imageWidth: fixture.header.imageWidth,
    imageHeight: fixture.header.imageHeight,
    sourceFixture: sourceFixture,
    sourceRep: rep,
    minLikelihood: PoseFrame.defaultMinLikelihood,
    frames: frames,
  );
}

double _round(double v) => (v * 10).roundToDouble() / 10;
