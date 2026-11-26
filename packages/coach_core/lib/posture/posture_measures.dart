import 'dart:math' as math;

import '../coaching/measurement.dart';
import '../coaching/plausibility.dart';
import '../fixtures/recording_script.dart';
import '../pose/landmark.dart';
import '../pose/pose_frame.dart';

// Side-view posture measurements for the posture check spike (D31).
//
// These are proxies. ML Kit's ear and shoulder landmarks estimate the ear
// and the shoulder joint centre, not the tragus, C7 or acromion that
// photo-based posture studies mark by hand, and there are no spine points,
// so upper-back curve cannot be measured at all. No value here is compared
// with a population cutoff: the check compares a person with their own
// earlier checks.
//
// All values are 2D, in image pixels (z is ignored), and every function
// returns `null` when it cannot measure.

/// Smallest horizontal nose-to-ear distance, in torso lengths, at which
/// [facingDirection] trusts which way the person faces: below it, the sign
/// of a few pixels' difference would decide the direction.
///
/// This is not a side-on check. Facing the camera, the nose still sits
/// about half a head-width from the near ear (an estimate: roughly 0.15
/// torso lengths), which passes; the gap is near zero only with the head
/// turned well away from the camera. Standing side-on is left to the setup
/// instructions, and the side-view depth check (D13) catches a person
/// standing the other way round.
///
/// Spike engineering choice, not a clinical threshold. Revisit with the
/// spike data.
const double minNoseOffset = 0.05;

/// Which way the person faces along the image x axis in a side view: `1`
/// when the nose is to the right of the near-side ear in the image, `-1`
/// when it is to the left.
///
/// `null` when the nose, near ear or torso length is not measurable, or the
/// nose is less than [minNoseOffset] torso lengths from the ear
/// horizontally. Throws [ArgumentError] for a front-view [context].
int? facingDirection(PoseFrame frame, MeasureContext context) {
  final near = _nearSide(context);
  final nose = context.point(frame, BodyPoint.nose, near);
  final ear = context.point(frame, BodyPoint.ear, near);
  final torso = context.bodySize(frame);
  if (nose == null || ear == null || torso == null) return null;
  final dx = nose.x - ear.x;
  if (dx.abs() < minNoseOffset * torso) return null;
  return dx > 0 ? 1 : -1;
}

/// Angle in degrees of the near shoulder → near ear line above the
/// horizontal, on the side the person faces.
///
/// 90 when the ear is directly above the shoulder, smaller as the ear moves
/// forward of it, above 90 when the ear is behind it. A stand-in for the
/// craniovertebral angle, which uses C7 and the tragus instead. Range
/// `(-180, 180]`; below 0 only if the ear is below the shoulder.
///
/// `null` when the facing direction, ear or shoulder is not measurable, or
/// the ear and shoulder coincide. Throws [ArgumentError] for a front-view
/// [context].
double? headAngle(PoseFrame frame, MeasureContext context) {
  final facing = facingDirection(frame, context);
  if (facing == null) return null;
  final near = _nearSide(context);
  final ear = context.point(frame, BodyPoint.ear, near);
  final shoulder = context.point(frame, BodyPoint.shoulder, near);
  if (ear == null || shoulder == null) return null;
  // Image y grows downwards, so "up" is shoulder.y - ear.y.
  final rise = shoulder.y - ear.y;
  final forward = (ear.x - shoulder.x) * facing;
  if (rise == 0 && forward == 0) return null;
  return math.atan2(rise, forward) * 180 / math.pi;
}

/// How far the near shoulder sits ahead of the near hip, horizontally, in
/// torso lengths (near shoulder to near hip): positive when ahead, negative
/// when behind, 0 when directly above.
///
/// `null` when the facing direction, shoulder, hip or torso length is not
/// measurable. Throws [ArgumentError] for a front-view [context].
double? shoulderAheadOfHip(PoseFrame frame, MeasureContext context) {
  final facing = facingDirection(frame, context);
  if (facing == null) return null;
  final near = _nearSide(context);
  final shoulder = context.point(frame, BodyPoint.shoulder, near);
  final hip = context.point(frame, BodyPoint.hip, near);
  final torso = context.bodySize(frame);
  if (shoulder == null || hip == null || torso == null) return null;
  return (shoulder.x - hip.x) * facing / torso;
}

Side _nearSide(MeasureContext context) {
  if (context.view != CameraView.side) {
    throw ArgumentError.value(
      context.view,
      'context.view',
      'posture measurements need a side view',
    );
  }
  return context.resolve(SideSelector.near)!;
}

/// Why a side-view frame gives no posture value, for diagnosing captures.
/// Checked in declaration order; the first that applies is reported.
enum PostureFrameIssue {
  /// The detector found no pose.
  noPose,

  /// The side-view depth check (D13) cannot tell: a shoulder or hip on one
  /// side is below the likelihood gate (often the far side, hidden by the
  /// body when standing side-on), a z is not finite, or both sides sit at
  /// exactly the same depth.
  depthUnknown,

  /// The depth check puts the other side nearest the camera: standing the
  /// other way round from the chosen near side, or a label swap.
  depthOtherSide,

  noseMissing,
  nearEarMissing,
  nearShoulderMissing,
  nearHipMissing,

  /// Every point is there, but the nose is too close to the ear
  /// horizontally to tell which way the person faces ([minNoseOffset]).
  /// Also reported, rarely, when the ear and shoulder coincide.
  facingUnreadable,
}

/// The first reason [raw] (a detector frame, before smoothing) gives no
/// [headAngle] in a side view with the gates the spike applies, or `null`
/// if it is measurable. Throws [ArgumentError] for a front-view [context].
PostureFrameIssue? postureFrameIssue(PoseFrame? raw, MeasureContext context) {
  final near = _nearSide(context);
  if (raw == null || raw.landmarks.isEmpty) return PostureFrameIssue.noPose;
  final depthNear = nearSideFromDepth(
    raw,
    minLikelihood: context.minLikelihood,
  );
  if (depthNear == null) return PostureFrameIssue.depthUnknown;
  if (depthNear != near) return PostureFrameIssue.depthOtherSide;
  Landmark? at(BodyPoint p) => context.point(raw, p, near);
  if (at(BodyPoint.nose) == null) return PostureFrameIssue.noseMissing;
  if (at(BodyPoint.ear) == null) return PostureFrameIssue.nearEarMissing;
  if (at(BodyPoint.shoulder) == null) {
    return PostureFrameIssue.nearShoulderMissing;
  }
  if (at(BodyPoint.hip) == null) return PostureFrameIssue.nearHipMissing;
  if (headAngle(raw, context) == null) {
    return PostureFrameIssue.facingUnreadable;
  }
  return null;
}
