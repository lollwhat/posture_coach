import 'dart:math' as math;

import '../coaching/coaching_session.dart';
import '../coaching/exercise.dart';
import '../coaching/measurement.dart' show MeasureContext, Side;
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

/// The fastest a landmark may move between two frames of a demonstration,
/// in body sizes ([MeasureContext.bodySize]) per second (M5 tracking check,
/// developer's choice 4 Dec). Faster moves are tracking glitches, such as
/// ML Kit swapping the left and right legs, which the stick figure would
/// show as a jump.
///
/// An engineering setting, not a clinical threshold. On every normal rep of
/// the 28 Nov tuning takes (both exercises), real movement peaked at 4.6
/// body sizes per second and glitches started at 15.3 (split squat take 5,
/// all reps; wall slide take 5 rep 4 at 24.0); 10 sits in that gap.
const demonstrationMaxSpeed = 10.0;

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
/// The clip is then checked for tracking glitches: if any landmark moves
/// faster than [maxSpeed] body sizes per second between two of its frames
/// ([fastestMove]), or no step can be measured, the rep is refused
/// ([checkTracking]).
///
/// Throws [DemonstrationRefused] if the definition counted fewer than [rep]
/// reps, flagged rep [rep] with any form rule, or the clip moves faster
/// than [maxSpeed] or cannot be checked. Throws [ArgumentError] for
/// a hold exercise, a fixture of another exercise, [rep] below 1, a side
/// view without [nearSide], or a front view with one.
DemonstrationClip makeDemonstration({
  required ExerciseDefinition exercise,
  required PoseFixture fixture,
  required String sourceFixture,
  required int rep,
  Side? nearSide,
  Duration padding = demonstrationPadding,
  double maxSpeed = demonstrationMaxSpeed,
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

  final clip = DemonstrationClip(
    exercise: exercise.id,
    cameraView: exercise.cameraView,
    imageWidth: fixture.header.imageWidth,
    imageHeight: fixture.header.imageHeight,
    sourceFixture: sourceFixture,
    sourceRep: rep,
    minLikelihood: PoseFrame.defaultMinLikelihood,
    frames: frames,
  );
  checkTracking(clip, session.context, maxSpeed: maxSpeed);
  return clip;
}

/// Throws [DemonstrationRefused] if [clip] has a landmark moving faster than
/// [maxSpeed] body sizes per second between two frames ([fastestMove]), or
/// if no step can be measured, so its tracking cannot be checked.
void checkTracking(
  DemonstrationClip clip,
  MeasureContext context, {
  double maxSpeed = demonstrationMaxSpeed,
}) {
  final source = 'rep ${clip.sourceRep} on ${clip.sourceFixture}';
  final move = fastestMove(clip, context);
  if (move == null) {
    throw DemonstrationRefused(
      '$source: tracking could not be checked (no two consecutive frames '
      'with a body size)',
    );
  }
  if (move.speed > maxSpeed) {
    throw DemonstrationRefused(
      '$source: ${move.joint.name} moves '
      '${move.speed.toStringAsFixed(1)} body sizes per second at '
      '${(move.at.inMilliseconds / 1000).toStringAsFixed(2)} s into the clip '
      '(limit $maxSpeed), likely a tracking glitch',
    );
  }
}

/// The fastest landmark move between two consecutive frames of [clip], in
/// body sizes per second, with the landmark and the clip time of the later
/// frame; `null` if no step can be measured.
///
/// Body size is [MeasureContext.bodySize] of the later frame (shoulder
/// width in a front view, near-side torso length in a side view). A step
/// whose later frame has no body size is skipped, and a landmark counts
/// only if both frames have it. Blind spots: a jump across a skipped step,
/// or a landmark missing for a frame either side of a swap, is never
/// compared, so a glitch next to a dropout can pass.
({double speed, Joint joint, Duration at})? fastestMove(
  DemonstrationClip clip,
  MeasureContext context,
) {
  ({double speed, Joint joint, Duration at})? fastest;
  for (var i = 1; i < clip.frames.length; i++) {
    final before = clip.frames[i - 1];
    final after = clip.frames[i];
    final size = context.bodySize(
      after.toPoseFrame(
        imageWidth: clip.imageWidth,
        imageHeight: clip.imageHeight,
      ),
    );
    if (size == null) continue;
    final seconds = (after.time - before.time).inMicroseconds / 1e6;
    for (final MapEntry(key: joint, value: p) in after.points.entries) {
      final q = before.points[joint];
      if (q == null) continue;
      final dx = p.x - q.x, dy = p.y - q.y;
      final speed = math.sqrt(dx * dx + dy * dy) / size / seconds;
      if (fastest == null || speed > fastest.speed) {
        fastest = (speed: speed, joint: joint, at: after.time);
      }
    }
  }
  return fastest;
}

double _round(double v) => (v * 10).roundToDouble() / 10;
