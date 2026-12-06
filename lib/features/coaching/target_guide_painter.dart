import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import 'pose_spike/skeleton_painter.dart';

/// Draws the good-rep target (D42, M4, M11) over the skeleton, with the
/// skeleton's display transform ([toPreviewXY], front camera mirrored).
///
/// - [TargetLine] (wall slide): a horizontal line, clipped to the preview.
/// - [TargetArc] (split squat): an arc at the knee that starts on the thigh
///   and spans the target angle towards the shin, with a ray at the target.
///
/// Reached is shown by a thicker stroke ([Strokes.overlayReached]) and a
/// tick, not by colour (visual design spec, developer's decision 5 Dec).
/// Nothing is drawn while [guide] is `null`.
///
/// [frame] gives the image size the guide's coordinates are in: the guide
/// is measured on the smoothed copy of that frame, which has the same size.
class TargetGuidePainter extends CustomPainter {
  TargetGuidePainter(
    this.guide,
    this.frame, {
    required this.mirrorDisplay,
    this.nearSide,
    required this.color,
    required this.reachedColor,
  }) : super(repaint: Listenable.merge([guide, frame]));

  final ValueListenable<TargetGuide?> guide;
  final ValueListenable<PoseFrame?> frame;
  final bool mirrorDisplay;

  /// The side facing the camera (side views), which fixes the side of the
  /// leg the arc goes on when the knee is nearly straight.
  final Side? nearSide;
  final Color color;
  final Color reachedColor;

  /// Arc radius as a share of the on-screen thigh length (display choice).
  static const arcRadiusShare = 0.45;

  /// Tick size in logical pixels (display choice).
  static const tickSize = 18.0;

  /// Length of the target ray, as a multiple of the arc radius (display
  /// choice).
  static const rayShare = 1.3;

  /// Above this on-screen knee angle the thigh and shin are too close to a
  /// straight line to tell which side the knee bends to from one frame, so
  /// the side comes from [nearSide] instead (display choice, not a
  /// threshold: it never affects counting or cues).
  static const nearlyStraightDegrees = 150.0;

  @override
  void paint(Canvas canvas, Size size) {
    final g = guide.value;
    final f = frame.value;
    if (g == null || f == null || f.imageWidth <= 0 || f.imageHeight <= 0) {
      return;
    }
    Offset at(ImagePoint p) => toPreviewXY(
      p.x,
      p.y,
      imageWidth: f.imageWidth,
      imageHeight: f.imageHeight,
      box: size,
      mirrorDisplay: mirrorDisplay,
    );
    final stroke = Paint()
      ..color = g.reached ? reachedColor : color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = g.reached ? Strokes.overlayReached : Strokes.overlay;

    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    switch (g) {
      case TargetLine(:final y, :final left, :final right):
        final a = at(ImagePoint(left, y));
        final b = at(ImagePoint(right, y));
        canvas.drawLine(a, b, stroke);
        if (g.reached) {
          // Beside the line's right end on screen, kept inside the preview.
          final end = a.dx > b.dx ? a : b;
          final x = end.dx.clamp(
            tickSize,
            math.max(tickSize, size.width - tickSize * 2),
          );
          _tick(canvas, Offset(x + tickSize / 2, end.dy - tickSize), stroke);
        }
      case TargetArc(:final vertex, :final from, :final to):
        final v = at(vertex);
        final thigh = at(from) - v;
        final shin = at(to) - v;
        if (thigh.distance == 0 || shin.distance == 0) break;
        final start = thigh.direction;
        // Sweep from the thigh towards the shin, whichever way round that
        // is on screen (mirroring flips it).
        var towardsShin = shin.direction - start;
        while (towardsShin <= -math.pi) {
          towardsShin += 2 * math.pi;
        }
        while (towardsShin > math.pi) {
          towardsShin -= 2 * math.pi;
        }
        final bent =
            towardsShin.abs() < nearlyStraightDegrees * math.pi / 180 &&
            towardsShin != 0;
        final sign = bent ? towardsShin.sign : _straightLegSign();
        final sweep = g.target * math.pi / 180 * sign;
        final r = thigh.distance * arcRadiusShare;
        canvas.drawArc(
          Rect.fromCircle(center: v, radius: r),
          start,
          sweep,
          false,
          stroke,
        );
        final ray = Offset.fromDirection(start + sweep, r * rayShare);
        canvas.drawLine(v, v + ray, stroke);
        if (g.reached) {
          _tick(
            canvas,
            v + Offset.fromDirection(start + sweep, r * rayShare + tickSize),
            stroke,
          );
        }
    }
    canvas.restore();
  }

  /// Which way to sweep (+1 clockwise on screen) for a nearly straight leg.
  /// In the un-mirrored image a person with the left side to the camera
  /// faces image left, so the back of the knee, where the angle opens, is
  /// to the image right of the thigh: clockwise from the thigh. The right
  /// side and a mirrored display each flip it. Without a side, clockwise.
  double _straightLegSign() {
    final imageSign = nearSide == Side.right ? -1.0 : 1.0;
    return mirrorDisplay ? -imageSign : imageSign;
  }

  /// A tick mark centred on [c].
  void _tick(Canvas canvas, Offset c, Paint paint) {
    const s = tickSize / 2;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - s, c.dy)
        ..lineTo(c.dx - s / 3, c.dy + s * 0.7)
        ..lineTo(c.dx + s, c.dy - s * 0.7),
      paint,
    );
  }

  @override
  bool shouldRepaint(TargetGuidePainter old) =>
      old.guide != guide ||
      old.frame != frame ||
      old.mirrorDisplay != mirrorDisplay ||
      old.nearSide != nearSide ||
      old.color != color ||
      old.reachedColor != reachedColor;
}
