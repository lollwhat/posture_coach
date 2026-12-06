import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

/// Colour for a joint's side. In the dev palette the user's anatomical left
/// is orange, used to check mirroring on device: raising the left arm must
/// move an orange limb. The coaching palette uses one colour for both.
Color sideColor(Joint joint, SkeletonPalette palette) =>
    joint.name.startsWith('left')
    ? palette.left
    : joint.name.startsWith('right')
    ? palette.right
    : palette.midline;

/// Maps a landmark in upright image pixels to a point in a preview box of
/// [box] size showing the whole image.
///
/// [mirrorDisplay] flips x for a mirrored (selfie) preview. Landmarks are
/// never mirrored themselves (the adapter guarantees un-mirrored
/// coordinates), so this is purely a display transform.
Offset toPreview(
  Landmark l, {
  required int imageWidth,
  required int imageHeight,
  required Size box,
  required bool mirrorDisplay,
}) => toPreviewXY(
  l.x,
  l.y,
  imageWidth: imageWidth,
  imageHeight: imageHeight,
  box: box,
  mirrorDisplay: mirrorDisplay,
);

/// [toPreview] for a bare image point ([x], [y] in upright image pixels),
/// e.g. a target guide's (M11).
Offset toPreviewXY(
  double x,
  double y, {
  required int imageWidth,
  required int imageHeight,
  required Size box,
  required bool mirrorDisplay,
}) {
  final px = x * box.width / imageWidth;
  final py = y * box.height / imageHeight;
  return Offset(mirrorDisplay ? box.width - px : px, py);
}

const _bones = <(Joint, Joint)>[
  (Joint.leftShoulder, Joint.rightShoulder),
  (Joint.leftHip, Joint.rightHip),
  (Joint.leftShoulder, Joint.leftElbow),
  (Joint.leftElbow, Joint.leftWrist),
  (Joint.rightShoulder, Joint.rightElbow),
  (Joint.rightElbow, Joint.rightWrist),
  (Joint.leftShoulder, Joint.leftHip),
  (Joint.rightShoulder, Joint.rightHip),
  (Joint.leftHip, Joint.leftKnee),
  (Joint.leftKnee, Joint.leftAnkle),
  (Joint.leftAnkle, Joint.leftHeel),
  (Joint.leftHeel, Joint.leftFootIndex),
  (Joint.rightHip, Joint.rightKnee),
  (Joint.rightKnee, Joint.rightAnkle),
  (Joint.rightAnkle, Joint.rightHeel),
  (Joint.rightHeel, Joint.rightFootIndex),
];

/// Draws the skeleton for the latest frame. Landmarks below
/// [PoseFrame.defaultMinLikelihood] are drawn faint so dropouts are visible.
///
/// Joints in [highlight] are ringed in the palette's highlight colour
/// (FC-4), a ring three times a landmark's size.
class SkeletonPainter extends CustomPainter {
  SkeletonPainter(
    this.frame, {
    required this.mirrorDisplay,
    required this.palette,
    this.highlight,
  }) : super(
         repaint: highlight == null
             ? frame
             : Listenable.merge([frame, highlight]),
       );

  final ValueListenable<PoseFrame?> frame;
  final bool mirrorDisplay;
  final SkeletonPalette palette;

  /// Joints a form rule is pointing at right now, or `null` for none.
  final ValueListenable<Set<Joint>>? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame.value;
    if (f == null || f.imageWidth <= 0 || f.imageHeight <= 0) return;
    Offset at(Landmark l) => toPreview(
      l,
      imageWidth: f.imageWidth,
      imageHeight: f.imageHeight,
      box: size,
      mirrorDisplay: mirrorDisplay,
    );
    bool strong(Landmark l) => l.likelihood >= PoseFrame.defaultMinLikelihood;

    for (final (a, b) in _bones) {
      final la = f.landmarks[a];
      final lb = f.landmarks[b];
      if (la == null || lb == null) continue;
      final ok = strong(la) && strong(lb);
      final color = a.name.startsWith('left') && b.name.startsWith('left')
          ? palette.left
          : a.name.startsWith('right') && b.name.startsWith('right')
          ? palette.right
          : palette.midline;
      canvas.drawLine(
        at(la),
        at(lb),
        Paint()
          ..color = color.withValues(alpha: ok ? 0.9 : 0.25)
          ..strokeWidth = ok ? 4 : 2,
      );
    }
    for (final MapEntry(key: joint, value: l) in f.landmarks.entries) {
      final alpha = strong(l) ? 1.0 : 0.3;
      final outline = palette.landmark;
      if (outline == null) {
        canvas.drawCircle(
          at(l),
          strong(l) ? 5 : 3,
          Paint()..color = sideColor(joint, palette).withValues(alpha: alpha),
        );
        continue;
      }
      // B3: a teal ring on a dark fill (M11 PR 2).
      final radius = strong(l) ? 6.0 : 4.0;
      if (palette.landmarkFill case final fill?) {
        canvas.drawCircle(
          at(l),
          radius,
          Paint()..color = fill.withValues(alpha: alpha),
        );
      }
      canvas.drawCircle(
        at(l),
        radius,
        Paint()
          ..color = outline.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    for (final joint in highlight?.value ?? const <Joint>{}) {
      final l = f.landmarks[joint];
      if (l == null) continue;
      canvas
        ..drawCircle(
          at(l),
          18,
          Paint()..color = palette.highlight.withValues(alpha: 0.35),
        )
        ..drawCircle(
          at(l),
          18,
          Paint()
            ..color = palette.highlight
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4,
        );
    }
  }

  @override
  bool shouldRepaint(SkeletonPainter old) =>
      old.frame != frame ||
      old.mirrorDisplay != mirrorDisplay ||
      old.palette != palette ||
      old.highlight != highlight;
}
