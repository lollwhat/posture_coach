import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

part 'silhouette.dart';

/// A still silhouette drawn from one frame of an exercise's demonstration
/// clip (U1, D54): a blue shirt, navy limbs and a grey far leg, fitted to a [size] square with
/// its proportions kept.
///
/// Pick the frame with `figureFrameIndex` and the far side with
/// `figureFarSide` (coach_core). For front-camera exercises pass
/// [mirror] so the figure faces the way the live preview shows the user.
///
/// If the frame lacks a joint the figure needs ([PoseFigure.requiredJoints]),
/// nothing is drawn: the widget is an empty [size] square, never a broken
/// figure. The figure is a picture; give it a [semanticLabel] where it is
/// the only thing naming the exercise, otherwise it is left out of the
/// semantics tree.
class PoseFigure extends StatelessWidget {
  const PoseFigure({
    super.key,
    required this.clip,
    required this.frameIndex,
    required this.size,
    this.farSide,
    this.mirror = true,
    this.semanticLabel,
  });

  final DemonstrationClip clip;

  /// Index into the clip's frames.
  final int frameIndex;

  /// Side of the square the figure is fitted into.
  final double size;

  /// The user's anatomical side drawn grey, or null for all ink.
  final Side? farSide;

  /// Flip left and right, as the front camera's preview does.
  final bool mirror;

  final String? semanticLabel;

  /// Joints every figure needs: the head (nose), shoulders, elbows,
  /// wrists, hips, knees and ankles on both sides.
  static const requiredJoints = {
    Joint.nose,
    Joint.leftShoulder,
    Joint.rightShoulder,
    Joint.leftElbow,
    Joint.rightElbow,
    Joint.leftWrist,
    Joint.rightWrist,
    Joint.leftHip,
    Joint.rightHip,
    Joint.leftKnee,
    Joint.rightKnee,
    Joint.leftAnkle,
    Joint.rightAnkle,
  };

  /// Whether [frame] has every joint the figure needs.
  static bool canDraw(DemonstrationFrame frame) =>
      requiredJoints.every(frame.points.containsKey);

  @override
  Widget build(BuildContext context) {
    final frame = (frameIndex >= 0 && frameIndex < clip.frames.length)
        ? clip.frames[frameIndex]
        : null;
    if (frame == null || !canDraw(frame)) {
      return SizedBox.square(
        key: const ValueKey('pose-figure-empty'),
        dimension: size,
      );
    }
    final colors = CoachColors.of(context);
    final figure = SizedBox.square(
      dimension: size,
      child: CustomPaint(
        key: const ValueKey('pose-figure'),
        painter: PoseFigurePainter(
          points: frame.points,
          motion: FigureMotion(clip),
          index: frameIndex,
          shirt: colors.accent,
          farSide: farSide,
          mirror: mirror,
          ink: colors.figure,
          far: colors.figureFar,
        ),
      ),
    );
    return semanticLabel == null
        ? ExcludeSemantics(child: figure)
        : Semantics(
            container: true,
            image: true,
            label: semanticLabel,
            child: ExcludeSemantics(child: figure),
          );
  }
}

/// Limb landmarks used to frame the figure.
const _limbs = <(Side?, List<Joint>)>[
  (Side.left, [Joint.leftShoulder, Joint.leftElbow, Joint.leftWrist]),
  (Side.right, [Joint.rightShoulder, Joint.rightElbow, Joint.rightWrist]),
  (
    Side.left,
    [Joint.leftHip, Joint.leftKnee, Joint.leftAnkle, Joint.leftFootIndex],
  ),
  (
    Side.right,
    [Joint.rightHip, Joint.rightKnee, Joint.rightAnkle, Joint.rightFootIndex],
  ),
];

/// Paints a [PoseFigure]. Public for tests of the fitting. Only for points
/// that pass [PoseFigure.canDraw]: it reads the required joints with `!`.
class PoseFigurePainter extends CustomPainter {
  PoseFigurePainter({
    required this.points,
    required this.farSide,
    required this.mirror,
    required this.ink,
    required this.far,
    this.rawBounds,
    this.motion,
    this.index = 0,
    this.shirt = D54.accent,
  });

  final FigureMotion? motion;
  final int index;
  final Color shirt;
  final Map<Joint, ImagePoint> points;

  /// The box to fit, in raw (mirrored image) units, instead of this
  /// frame's own. An animated figure passes the union over its frames
  /// ([unionBounds]) so its scale and position stay put while it moves.
  final Rect? rawBounds;

  /// The union of [frames]' own boxes, each as [fit] measures it (limbs
  /// and head). Only frames that pass [PoseFigure.canDraw]'s joint check
  /// should be given.
  static Rect unionBounds(
    Iterable<Map<Joint, ImagePoint>> frames, {
    required bool mirror,
  }) {
    Rect? all;
    for (final f in frames) {
      final b = PoseFigurePainter(
        points: f,
        farSide: null,
        mirror: mirror,
        // Colours play no part in the box.
        ink: D54.figure,
        far: D54.figureFar,
      )._ownBounds();
      all = all == null ? b : all.expandToInclude(b);
    }
    return all ?? Rect.zero;
  }

  final Side? farSide;
  final bool mirror;
  final Color ink;
  final Color far;

  /// Retain the original framing allowance around the joint centres.
  static const strokeShare = 0.06;

  /// Head radius as a share of the torso length (shoulder to hip midpoints).
  static const headShare = 0.3;

  /// Space left round the figure, as a share of the box side.
  static const marginShare = 0.08;

  Offset _raw(Joint j) {
    final p = points[j]!;
    return Offset(mirror ? -p.x : p.x, p.y);
  }

  Offset _mid(Joint a, Joint b) => (_raw(a) + _raw(b)) / 2;

  /// The figure's head centre and radius in raw (image) units.
  (Offset, double) _head() {
    final shoulders = _mid(Joint.leftShoulder, Joint.rightShoulder);
    final hips = _mid(Joint.leftHip, Joint.rightHip);
    final torso = (shoulders - hips).distance;
    final centre =
        (points.containsKey(Joint.leftEar) &&
            points.containsKey(Joint.rightEar))
        ? _mid(Joint.leftEar, Joint.rightEar)
        : _raw(Joint.nose);
    return (centre, math.max(torso * headShare, 1));
  }

  Rect _ownBounds() {
    final (head, r) = _head();
    final all = [
      for (final (_, chain) in _limbs)
        for (final j in chain)
          if (points.containsKey(j)) _raw(j),
      head - Offset(r, r),
      head + Offset(r, r),
    ];
    var minX = all.first.dx, maxX = minX, minY = all.first.dy, maxY = minY;
    for (final p in all) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  /// Maps raw points into [size]: one scale for both axes, centred.
  ({double scale, Offset offset}) fit(Size size) {
    // A deeply bent profile is wider at shoe level. Give the rear toe
    // clearance from the decorative arc when fitting a single still.
    final bounds = rawBounds ?? _ownBounds();
    final inset = farSide != null && rawBounds == null ? .026 : 0.0;
    final (minX, minY) = (bounds.left, bounds.top);
    final (maxX, maxY) = (bounds.right, bounds.bottom);
    final stroke = size.shortestSide * strokeShare;
    final pad = size.shortestSide * (marginShare + inset) + stroke / 2;
    final w = math.max(maxX - minX, 1e-6);
    final h = math.max(maxY - minY, 1e-6);
    final scale = math.min(
      (size.width - 2 * pad) / w,
      (size.height - 2 * pad) / h,
    );
    final offset = Offset(
      (size.width - w * scale) / 2 - minX * scale,
      (size.height - h * scale) / 2 - minY * scale,
    );
    return (scale: scale, offset: offset);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (:scale, :offset) = fit(size);
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
    _Silhouette(canvas, this).draw();
    canvas.restore();
  }

  @override
  bool shouldRepaint(PoseFigurePainter old) =>
      !identical(old.points, points) ||
      old.farSide != farSide ||
      old.mirror != mirror ||
      old.ink != ink ||
      old.shirt != shirt ||
      old.motion?.clip != motion?.clip ||
      old.index != index ||
      old.far != far ||
      old.rawBounds != rawBounds;
}
