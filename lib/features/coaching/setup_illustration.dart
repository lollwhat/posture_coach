import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../../app/widgets/pose_figure.dart';

/// A mirrored front-camera preview. The accompanying setup text supplies
/// the same information to screen readers, including the framing limits.
class SetupIllustration extends StatelessWidget {
  const SetupIllustration({super.key, required this.nearSide});

  /// Null for the front view. The split stance leads with the near leg.
  final Side? nearSide;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final profile = nearSide != null;
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 136 / 206,
        child: LayoutBuilder(
          builder: (_, constraints) => ClipRRect(
            borderRadius: BorderRadius.circular(
              constraints.maxWidth * 18 / 136,
            ),
            child: CustomPaint(
              painter: _PhoneView(colors, profile),
              foregroundPainter: PoseFigurePainter(
                points: profile ? _splitStance(nearSide!) : _raisedArms,
                farSide: nearSide?.other,
                mirror: true,
                ink: colors.figure,
                shirt: colors.accent,
                far: colors.figureFar,
                // Allow for hands and shoes beyond the landmark centres.
                // The wall view intentionally ends below the knees.
                rawBounds: profile
                    ? const Rect.fromLTRB(-180, -155, 180, 535)
                    : const Rect.fromLTRB(-150, -250, 150, 365),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Illustration coordinates only, in the renderer's unmirrored image space.
// Origin at the shoulders. No recorded or live frame is involved.
const _raisedArms = {
  Joint.nose: ImagePoint(0, -52),
  Joint.leftShoulder: ImagePoint(43, 0),
  Joint.rightShoulder: ImagePoint(-43, 0),
  Joint.leftElbow: ImagePoint(101, -66),
  Joint.rightElbow: ImagePoint(-101, -66),
  Joint.leftWrist: ImagePoint(85, -148),
  Joint.rightWrist: ImagePoint(-85, -148),
  Joint.leftHip: ImagePoint(25, 140),
  Joint.rightHip: ImagePoint(-25, 140),
  Joint.leftKnee: ImagePoint(36, 285),
  Joint.rightKnee: ImagePoint(-36, 285),
  Joint.leftAnkle: ImagePoint(40, 425),
  Joint.rightAnkle: ImagePoint(-40, 425),
};

Map<Joint, ImagePoint> _splitStance(Side near) {
  final left = near == Side.left;
  final direction = left ? -1.0 : 1.0;
  ImagePoint point(double x, double y) => ImagePoint(x * direction, y);
  return {
    Joint.nose: point(26, -39),
    Joint.leftShoulder: point(4, 0),
    Joint.rightShoulder: point(4, 0),
    Joint.leftElbow: point(-50, 63),
    Joint.rightElbow: point(-50, 63),
    Joint.leftWrist: point(-8, 128),
    Joint.rightWrist: point(-8, 128),
    Joint.leftHip: point(0, 160),
    Joint.rightHip: point(0, 160),
    left ? Joint.leftKnee : Joint.rightKnee: point(84, 306),
    left ? Joint.leftAnkle : Joint.rightAnkle: point(120, 465),
    left ? Joint.rightKnee : Joint.leftKnee: point(-75, 301),
    left ? Joint.rightAnkle : Joint.leftAnkle: point(-163, 452),
    left ? Joint.rightFootIndex : Joint.leftFootIndex: point(-135, 493),
  };
}

class _PhoneView extends CustomPainter {
  const _PhoneView(this.colors, this.profile);
  final CoachColors colors;
  final bool profile;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 136, size.height / 206);
    final paint = Paint()..color = colors.accentTint;
    canvas.drawPaint(paint);
    paint.color = colors.line;
    if (profile) {
      canvas.drawRect(const Rect.fromLTWH(0, 170, 136, 36), paint);
      canvas.drawOval(
        const Rect.fromLTWH(17, 177, 102, 10),
        paint..color = colors.figureFar.withValues(alpha: .24),
      );
    } else {
      // Wall corner and skirting behind the legs.
      canvas.drawRect(const Rect.fromLTWH(0, 0, 15, 206), paint);
      canvas.drawRect(const Rect.fromLTWH(15, 187, 121, 19), paint);
    }
    paint.color = colors.figure;
    canvas.drawRRect(
      RRect.fromLTRBR(55, 7, 81, 13, const Radius.circular(3)),
      paint,
    );
    canvas.drawCircle(
      const Offset(76, 10),
      1.5,
      paint..color = colors.accentTint,
    );
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = colors.figure;
    canvas.drawRRect(
      RRect.fromLTRBR(1.5, 1.5, 134.5, 204.5, const Radius.circular(17)),
      paint,
    );
    paint
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = colors.accent;
    for (final x in [-1.0, 1.0]) {
      for (final y in [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(68 + x * 56, 106 + y * 86);
        canvas.scale(x, y);
        canvas.drawPath(
          Path()
            ..moveTo(-14, 0)
            ..lineTo(-6, 0)
            ..quadraticBezierTo(0, 0, 0, -6)
            ..lineTo(0, -14),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_PhoneView old) =>
      old.profile != profile || old.colors != colors;
}
