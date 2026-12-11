import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import 'skeleton_painter.dart';

/// Draws the good-rep target (D42, M4, M11) over the skeleton as a game
/// target (target mode, D61), with the skeleton's display transform
/// ([toPreviewXY], front camera mirrored).
///
/// - [TargetLine] (wall slide): a horizontal line, clipped to the preview,
///   with a glowing ring marker at each end.
/// - [TargetArc] (split squat): an arc at the knee that starts on the thigh
///   and spans the target angle towards the shin, with a ray at the target
///   and a glowing ring marker at the ray's end.
///
/// Reached is shown by shape and size, not by colour alone (visual design
/// spec, developer's decision 5 Dec, kept by D61): a thicker stroke
/// ([Strokes.overlayReached]), the markers filled and larger, and a tick.
/// While [burst] runs (0 to 1, about half a second from a hit), each marker
/// also flashes and sends out an expanding ring; with Reduce Motion there
/// is no [burst] and the filled markers and tick are all that show.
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
    this.burst,
  }) : super(repaint: Listenable.merge([guide, frame, ?burst]));

  final ValueListenable<TargetGuide?> guide;
  final ValueListenable<PoseFrame?> frame;
  final bool mirrorDisplay;

  /// The side facing the camera (side views), which fixes the side of the
  /// leg the arc goes on when the knee is nearly straight.
  final Side? nearSide;
  final Color color;
  final Color reachedColor;

  /// Progress of the burst after a hit, 0 to 1; no burst at 0 or 1, or
  /// when `null` (Reduce Motion, M12).
  final ValueListenable<double>? burst;

  /// Arc radius as a share of the on-screen thigh length (display choice).
  static const arcRadiusShare = 0.45;

  /// Tick size in logical pixels (display choice).
  static const tickSize = 18.0;

  /// Length of the target ray, as a multiple of the arc radius (display
  /// choice).
  static const rayShare = 1.3;

  /// Marker radius in logical pixels, before and once reached (display
  /// choices, D61).
  static const markerRadius = 11.0;
  static const markerReachedRadius = 15.0;

  /// The glow around a marker: a wide translucent ring (display choice;
  /// no blur, to keep the per-frame cost low, NF-1).
  static const glowWidth = 8.0;
  static const glowAlpha = 0.35;

  /// How far the burst ring travels beyond the reached marker, in logical
  /// pixels (display choice, D61).
  static const burstReach = 56.0;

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
        _marker(canvas, a, reached: g.reached);
        _marker(canvas, b, reached: g.reached);
        if (g.reached) {
          // Above the line's right end on screen, clear of its marker and
          // kept inside the preview.
          final end = a.dx > b.dx ? a : b;
          final x = end.dx
              .clamp(tickSize, math.max(tickSize, size.width - tickSize))
              .toDouble();
          _tick(
            canvas,
            Offset(x, end.dy - markerReachedRadius - tickSize),
            stroke,
          );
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
        _marker(canvas, v + ray, reached: g.reached);
        if (g.reached) {
          _tick(
            canvas,
            v +
                Offset.fromDirection(
                  start + sweep,
                  r * rayShare + markerReachedRadius + tickSize,
                ),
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

  /// A target marker centred on [c]: a ring with a glow, filled and larger
  /// once [reached], plus the burst while it runs.
  void _marker(Canvas canvas, Offset c, {required bool reached}) {
    final radius = reached ? markerReachedRadius : markerRadius;
    final main = reached ? reachedColor : color;
    canvas.drawCircle(
      c,
      radius + glowWidth / 2,
      Paint()
        ..color = main.withValues(alpha: glowAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = glowWidth,
    );
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..color = main
        ..style = reached ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = Strokes.overlay * 0.6,
    );
    final t = burst?.value ?? 0;
    if (t <= 0 || t >= 1) return;
    final fade = 1 - t;
    // Flash: a filled disc that swells and fades.
    canvas.drawCircle(
      c,
      markerReachedRadius * (1 + 0.6 * t),
      Paint()..color = reachedColor.withValues(alpha: 0.6 * fade),
    );
    // Ring: expands outwards, thinning as it goes.
    canvas.drawCircle(
      c,
      markerReachedRadius + burstReach * t,
      Paint()
        ..color = reachedColor.withValues(alpha: fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 + (Strokes.overlayReached - 1) * fade,
    );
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
      old.reachedColor != reachedColor ||
      old.burst != burst;
}

/// The target layer of the live screen (target mode, D61): draws
/// [TargetGuidePainter] and runs its burst, once each time [hits] goes up
/// (a rep first reaching the target, [CoachUpdate.targetHit]).
///
/// With Reduce Motion on (`MediaQuery.disableAnimations`, M12) there is no
/// burst: the painter gets none, and the reached state (filled markers and
/// a tick) is the only sign of a hit.
class TargetGuideLayer extends StatefulWidget {
  const TargetGuideLayer({
    super.key,
    required this.guide,
    required this.frame,
    required this.hits,
    required this.mirrorDisplay,
    this.nearSide,
    required this.color,
    required this.reachedColor,
  });

  final ValueListenable<TargetGuide?> guide;
  final ValueListenable<PoseFrame?> frame;
  final ValueListenable<int> hits;
  final bool mirrorDisplay;
  final Side? nearSide;
  final Color color;
  final Color reachedColor;

  @override
  State<TargetGuideLayer> createState() => _TargetGuideLayerState();
}

class _TargetGuideLayerState extends State<TargetGuideLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: Motion.targetBurst,
  );
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _burst,
    curve: Motion.targetBurstCurve,
  );
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    widget.hits.addListener(_onHit);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) _burst.value = 0;
  }

  @override
  void didUpdateWidget(TargetGuideLayer old) {
    super.didUpdateWidget(old);
    if (old.hits != widget.hits) {
      old.hits.removeListener(_onHit);
      widget.hits.addListener(_onHit);
    }
  }

  @override
  void dispose() {
    widget.hits.removeListener(_onHit);
    _curved.dispose();
    _burst.dispose();
    super.dispose();
  }

  void _onHit() {
    if (_reduceMotion) return;
    _burst.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const Key('target-guide'),
    painter: TargetGuidePainter(
      widget.guide,
      widget.frame,
      mirrorDisplay: widget.mirrorDisplay,
      nearSide: widget.nearSide,
      color: widget.color,
      reachedColor: widget.reachedColor,
      burst: _reduceMotion ? null : _curved,
    ),
  );
}
