import 'dart:math' as math;

import '../pose/landmark.dart';

// 2D geometry in image pixel coordinates (x right, y down). z is ignored:
// angles are measured in the camera plane. Every function takes nullable
// landmarks and returns `null` when it cannot measure (a missing landmark or
// a zero-length segment), so "not measurable" flows through to the caller.

/// Interior angle at [vertex] between the segments to [a] and [c], in
/// degrees `[0, 180]`. A straight limb is 180.
double? jointAngle(Landmark? a, Landmark? vertex, Landmark? c) {
  if (a == null || vertex == null || c == null) return null;
  final v1x = a.x - vertex.x, v1y = a.y - vertex.y;
  final v2x = c.x - vertex.x, v2y = c.y - vertex.y;
  final n1 = math.sqrt(v1x * v1x + v1y * v1y);
  final n2 = math.sqrt(v2x * v2x + v2y * v2y);
  if (n1 == 0 || n2 == 0) return null;
  final cos = ((v1x * v2x + v1y * v2y) / (n1 * n2)).clamp(-1.0, 1.0);
  return math.acos(cos) * 180 / math.pi;
}

/// Angle in degrees `[0, 180]` between the segment [from] → [to] and
/// straight up in the image. 0 means [to] is directly above [from], 90 means
/// level, 180 directly below. Unsigned: leaning left or right reads the same.
double? tiltFromVertical(Landmark? from, Landmark? to) {
  if (from == null || to == null) return null;
  final dx = to.x - from.x, dy = to.y - from.y;
  final n = math.sqrt(dx * dx + dy * dy);
  if (n == 0) return null;
  // Up is (0, -1) because image y increases downwards.
  final cos = (-dy / n).clamp(-1.0, 1.0);
  return math.acos(cos) * 180 / math.pi;
}

/// Straight-line distance in pixels, or `null` if either is missing.
double? distance(Landmark? a, Landmark? b) {
  if (a == null || b == null) return null;
  final dx = b.x - a.x, dy = b.y - a.y;
  return math.sqrt(dx * dx + dy * dy);
}

/// How far [to] is above [from], in pixels (negative if below).
double? heightAbove(Landmark? from, Landmark? to) {
  if (from == null || to == null) return null;
  return from.y - to.y;
}
