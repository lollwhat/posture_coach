part of 'pose_figure.dart';

/// Display geometry only. A clip has one body scale and fixed foot contacts.
/// Keep measured frame points separate from these illustration adjustments.
class FigureMotion {
  FigureMotion(this.clip);
  final DemonstrationClip clip;
  late final double _torso = _median([
    for (final f in clip.frames)
      if (PoseFigure.canDraw(f))
        (_mid(f.points, Joint.leftShoulder, Joint.rightShoulder) -
                _mid(f.points, Joint.leftHip, Joint.rightHip))
            .distance,
  ]);
  static Offset _mid(Map<Joint, ImagePoint> p, Joint a, Joint b) =>
      Offset((p[a]!.x + p[b]!.x) / 2, (p[a]!.y + p[b]!.y) / 2);
  static double _median(List<double> values) {
    values.sort();
    return values[values.length ~/ 2];
  }

  final _contacts = <Joint, Offset>{};
  Offset _contact(Joint key) => _contacts.putIfAbsent(key, () {
    final points = clip.frames
        .map((f) => f.points[key])
        .whereType<ImagePoint>();
    return Offset(
      _median([for (final p in points) p.x]),
      _median([for (final p in points) p.y]),
    );
  });

  // Retain the measured trunk axis. Dampen high-frequency landmark jitter
  // symmetrically so the limbs do not lag the recording.
  Offset _point(int i, Joint j) {
    final p = clip.frames[i].points[j]!;
    final here = Offset(p.x, p.y);
    if (j == Joint.leftShoulder ||
        j == Joint.rightShoulder ||
        j == Joint.leftHip ||
        j == Joint.rightHip) {
      return here;
    }
    Offset neighbour(int n) {
      if (n < 0 || n >= clip.frames.length) return here;
      final q = clip.frames[n].points[j];
      return q == null ? here : Offset(q.x, q.y);
    }

    return here * .56 + (neighbour(i - 1) + neighbour(i + 1)) * .22;
  }
}

/// Paths use local coordinates down a bone, with its endpoints at 0 and
/// 100. Scale the length separately to keep limb widths stable in motion.
class _Silhouette {
  _Silhouette(this.canvas, this.painter);
  final Canvas canvas;
  final PoseFigurePainter painter;
  Color get ink => painter.ink;
  Color get blue => painter.shirt;
  bool get profile => painter.farSide != null;
  double get width => profile ? 1.19 : 1;
  final paint = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  late final double unit;
  late final Offset shoulders, hips;

  // Work in the mirrored front / right-facing profile used to draw the art.
  // Reflect the entire drawing for the opposite orientation.
  double get direction => painter.farSide == Side.left ? 1 : -1;
  Offset _art(Offset v) => Offset(v.dx * direction, v.dy) / unit;
  Offset point(Joint key) {
    final p = painter.points[key]!;
    return _art(painter.motion?._point(painter.index, key) ?? Offset(p.x, p.y));
  }

  Offset contact(Joint key) =>
      painter.motion == null ? point(key) : _art(painter.motion!._contact(key));
  double angle(Offset a, Offset b) => math.atan2(a.dx - b.dx, b.dy - a.dy);
  void local(
    Offset anchor,
    double radians,
    void Function() draw, {
    double x = 1,
    double y = 1,
  }) {
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(radians);
    canvas.scale(x, y);
    draw();
    canvas.restore();
  }

  final _fills = <Color, Paint>{};
  Paint _fill(Color color) =>
      _fills.putIfAbsent(color, () => Paint()..color = color);
  void fill(Color color, Path path) => canvas.drawPath(path, _fill(color));
  void dot(Color color, Offset at, double radius) =>
      canvas.drawCircle(at, radius, _fill(color));
  void line(Color color, double w, Offset a, Offset b) => canvas.drawLine(
    a,
    b,
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = color,
  );
  void bone(Offset a, Offset b, Color color, Path path) => local(
    a,
    angle(a, b),
    () => fill(color, path),
    x: width,
    y: (a - b).distance / 100,
  );

  void draw() {
    // Reference art is sized for a 140-unit frontal or 160-unit side torso.
    final torso =
        painter.motion?._torso ??
        (painter._mid(Joint.leftShoulder, Joint.rightShoulder) -
                painter._mid(Joint.leftHip, Joint.rightHip))
            .distance;
    if (torso <= 0) return;
    unit = torso / (profile ? 160 : 140);
    canvas.scale((painter.mirror ? -1 : 1) * direction * unit, unit);
    shoulders = (point(Joint.leftShoulder) + point(Joint.rightShoulder)) / 2;
    hips = (point(Joint.leftHip) + point(Joint.rightHip)) / 2;
    final far = painter.farSide ?? Side.right;
    leg(far);
    leg(far.other);
    line(ink, 44 * width, point(Joint.leftHip), point(Joint.rightHip));
    if (profile) {
      dot(ink, hips, 34);
    } else {
      local(hips, angle(shoulders, hips), () => fill(ink, _waist));
    }
    final ears =
        painter.points.containsKey(Joint.leftEar) &&
        painter.points.containsKey(Joint.rightEar);
    final head = ears
        ? (point(Joint.leftEar) + point(Joint.rightEar)) / 2
        : point(Joint.nose);
    final skull =
        head + (profile ? const Offset(-10, -24) : const Offset(0, -4));
    if (profile) {
      final root = shoulders + const Offset(12, 1);
      local(
        root,
        angle(root, skull),
        () => fill(ink, _neck),
        y: (root - skull).distance / 47,
      );
    } else {
      line(ink, 27, skull, shoulders);
      arm(Side.left);
      arm(Side.right);
    }
    local(
      shoulders,
      angle(shoulders, hips),
      () => fill(blue, profile ? _profileShirt : _shirt),
      y: (hips - shoulders).distance / 100,
    );
    if (profile) arm(far.other);
    local(
      skull,
      profile && ears ? angle(head, point(Joint.nose)) - .06 : 0,
      () => fill(ink, profile ? _profileHead : _head),
    );
  }

  void leg(Side side) {
    final left = side == Side.left;
    final hip = point(left ? Joint.leftHip : Joint.rightHip);
    final knee = point(left ? Joint.leftKnee : Joint.rightKnee);
    final ankleKey = left ? Joint.leftAnkle : Joint.rightAnkle;
    final toeKey = left ? Joint.leftFootIndex : Joint.rightFootIndex;
    final far = side == painter.farSide;
    final color = far ? painter.far : ink;
    var ankle = contact(ankleKey);
    if (far) {
      // Keep the toe planted while the heel follows the measured ankle.
      final hasToe = painter.points.containsKey(toeKey);
      final toe = hasToe ? contact(toeKey) : ankle + const Offset(0, 47);
      final dx = hasToe ? point(ankleKey).dx - point(toeKey).dx : 0.0;
      final turn = math.asin((dx / 47).clamp(-.82, .82));
      ankle = toe + Offset(47 * math.sin(turn), -47 * math.cos(turn));
      local(toe, turn, () => fill(color, _rearShoe));
      local(toe, 0, () => fill(color, _toe));
    } else if (profile) {
      local(ankle, 0, () => fill(ink, _shoe));
    } else {
      local(ankle, 0, () => fill(ink, _frontShoe), x: left ? 1 : -1);
    }
    bone(knee, ankle, color, _calf);
    dot(color, knee, 14.3 * width);
    bone(hip, knee, color, _thigh);
    dot(ink, hip, 23 * width);
    bone(hip, knee, ink, _shorts);
  }

  void arm(Side side) {
    final left = side == Side.left;
    var shoulder = point(left ? Joint.leftShoulder : Joint.rightShoulder);
    var elbow = point(left ? Joint.leftElbow : Joint.rightElbow);
    var wrist = point(left ? Joint.leftWrist : Joint.rightWrist);
    if (profile) {
      // The illustrated hand rests by the hip. Solve the two-link arm back
      // from it, without changing any measured trunk or leg positions.
      shoulder = Offset.lerp(shoulder, shoulders, .85)!;
      wrist = Offset.lerp(hips + const Offset(-10, -32), wrist, .15)!;
      final delta = wrist - shoulder;
      final d = delta.distance;
      if (d > 0) {
        final along = (d * d + 84 * 84 - 78 * 78) / (2 * d);
        final back = math.sqrt(math.max(0, 84 * 84 - along * along));
        elbow =
            shoulder + (delta * along + Offset(-delta.dy, delta.dx) * back) / d;
      }
    }
    bone(shoulder, elbow, ink, _upperArm);
    dot(ink, elbow, 12 * width);
    bone(elbow, wrist, ink, _forearm);
    dot(ink, wrist, 8 * width);
    if (profile) {
      local(wrist, -.12, () {
        fill(ink, _hipPalm);
        for (var i = 0; i < 4; i++) {
          line(
            ink,
            4.5,
            Offset(12, -7 + i * 4.6),
            Offset(const [29.0, 32.0, 31.0, 27.0][i], -5 + i * 4.4),
          );
        }
        line(ink, 5, const Offset(3, -6), const Offset(17, -12));
      });
    } else {
      final index = left ? Joint.leftIndex : Joint.rightIndex;
      final pinky = left ? Joint.leftPinky : Joint.rightPinky;
      final tip =
          painter.points.containsKey(index) && painter.points.containsKey(pinky)
          ? Offset.lerp(point(index), point(pinky), .22)!
          : wrist + (wrist - elbow);
      local(wrist, angle(wrist, tip), () {
        fill(ink, _palm);
        for (var i = 0; i < 4; i++) {
          line(
            ink,
            4.65,
            Offset(i * 5.5 - 8, 15),
            Offset(i * 6.0 - 9, const [29.0, 35.0, 37.0, 33.0][i]),
          );
        }
        line(ink, 5, const Offset(6, 7), const Offset(16, 20));
      }, x: left ? 1 : -1);
    }
    local(
      shoulder,
      angle(shoulder, elbow),
      () {
        if (profile) fill(ink, _seam);
        fill(blue, profile ? _profileSleeve : _sleeve);
      },
      x: width,
      y: width,
    );
  }

  static final _calf = Path()
    ..moveTo(-14, 0)
    ..cubicTo(-13, 14, -19, 21, -16, 43)
    ..cubicTo(-13, 65, -8, 77, -9, 101)
    ..lineTo(9, 101)
    ..cubicTo(8, 78, 15, 58, 16, 39)
    ..quadraticBezierTo(17, 23, 14, 0)
    ..close();
  static final _thigh = Path()
    ..moveTo(-21, 0)
    ..quadraticBezierTo(-23, 50, -14, 100)
    ..lineTo(14, 100)
    ..quadraticBezierTo(24, 49, 21, 0)
    ..close();
  static final _shorts = Path()
    ..moveTo(-23, 0)
    ..quadraticBezierTo(-26, 27, -21, 65)
    ..quadraticBezierTo(0, 68, 21, 65)
    ..quadraticBezierTo(26, 25, 23, 0)
    ..close();
  static final _frontShoe = Path()
    ..moveTo(-9, -4)
    ..quadraticBezierTo(-14, 0, -13, 10)
    ..cubicTo(-13, 17, -24, 25, -18, 32)
    ..quadraticBezierTo(-14, 37, 11, 35)
    ..quadraticBezierTo(17, 34, 15, 26)
    ..lineTo(9, -4)
    ..close();
  static final _rearShoe = Path()
    ..moveTo(-12, -8)
    ..quadraticBezierTo(-18, -10, -18, -15)
    ..lineTo(-19, -55)
    ..quadraticBezierTo(-18, -66, -8, -65)
    ..lineTo(7, -61)
    ..quadraticBezierTo(17, -56, 11, -43)
    ..cubicTo(4, -24, 10, -20, 13, -11)
    ..lineTo(12, -8)
    ..close();
  static final _toe = Path()
    ..moveTo(-12, -13)
    ..quadraticBezierTo(-6, -24, 8, -13)
    ..cubicTo(13, -7, 25, -8, 25, 1)
    ..quadraticBezierTo(24, 6, 14, 6)
    ..lineTo(-8, 6)
    ..quadraticBezierTo(-17, 6, -12, -13)
    ..close();
  static final _shoe = Path()
    ..moveTo(-12, -4)
    ..quadraticBezierTo(0, 2, 11, -5)
    ..cubicTo(18, 4, 24, 13, 41, 18)
    ..quadraticBezierTo(53, 20, 53, 29)
    ..quadraticBezierTo(52, 34, 42, 34)
    ..lineTo(-16, 34)
    ..quadraticBezierTo(-22, 33, -19, 24)
    ..close();
  static final _waist = Path()
    ..moveTo(-42, -13)
    ..quadraticBezierTo(-50, 5, -45, 29)
    ..quadraticBezierTo(-20, 25, 0, 31)
    ..quadraticBezierTo(16, 25, 46, 29)
    ..lineTo(42, -13)
    ..close();
  static final _neck = Path()
    ..moveTo(-18, -8)
    ..quadraticBezierTo(-12, 17, -17, 47)
    ..lineTo(15, 47)
    ..quadraticBezierTo(11, 18, 19, -7)
    ..close();
  static final _upperArm = Path()
    ..moveTo(-15, 0)
    ..quadraticBezierTo(-17, 60, -12, 100)
    ..lineTo(12, 100)
    ..quadraticBezierTo(17, 57, 15, 0)
    ..close();
  static final _forearm = Path()
    ..moveTo(-12, 0)
    ..cubicTo(-15, 30, -10, 62, -8, 101)
    ..lineTo(8, 101)
    ..cubicTo(9, 69, 15, 41, 12, 0)
    ..close();
  static final _hipPalm = Path()
    ..moveTo(-7, -6)
    ..quadraticBezierTo(3, -11, 15, -10)
    ..lineTo(18, 7)
    ..quadraticBezierTo(5, 14, -5, 9)
    ..close();
  static final _palm = Path()
    ..moveTo(-8, -2)
    ..cubicTo(-9, 4, -13, 10, -11, 19)
    ..quadraticBezierTo(0, 24, 11, 18)
    ..quadraticBezierTo(13, 11, 8, -2)
    ..close();
  static final _seam = Path()
    ..moveTo(-14, 0)
    ..quadraticBezierTo(-23, 20, -17, 37)
    ..lineTo(-4, 28)
    ..close();
  static final _profileSleeve = Path()
    ..moveTo(-16, 0)
    ..cubicTo(-15, -20, 16, -19, 17, 0)
    ..lineTo(16, 33)
    ..quadraticBezierTo(0, 29, -16, 33)
    ..close();
  static final _sleeve = Path()
    ..moveTo(-17, -2)
    ..quadraticBezierTo(-16, -17, 0, -17)
    ..quadraticBezierTo(17, -17, 17, 0)
    ..lineTo(16, 35)
    ..quadraticBezierTo(0, 32, -16, 35)
    ..close();
  static final _profileShirt = Path()
    ..moveTo(-32, 18)
    ..quadraticBezierTo(-32, -9, 2, -11)
    ..quadraticBezierTo(18, -10, 28, -4)
    ..cubicTo(42, 6, 45, 21, 40, 38)
    ..quadraticBezierTo(33, 63, 35, 88)
    ..quadraticBezierTo(20, 87, 0, 92)
    ..quadraticBezierTo(-20, 96, -34, 90)
    ..cubicTo(-23, 67, -33, 37, -32, 18)
    ..close();
  static final _shirt = Path()
    ..moveTo(-41, -11)
    ..quadraticBezierTo(-24, -12, -14, -17)
    ..cubicTo(-13, -9, 13, -9, 14, -17)
    ..quadraticBezierTo(27, -12, 41, -11)
    ..lineTo(51, 10)
    ..cubicTo(45, 39, 35, 56, 44, 90)
    ..quadraticBezierTo(0, 94, -44, 90)
    ..cubicTo(-36, 55, -44, 42, -51, 10)
    ..close();
  static final _profileHead = Path()
    ..moveTo(-30, 0)
    ..cubicTo(-34, -44, 30, -47, 31, -6)
    ..quadraticBezierTo(33, 29, 21, 32)
    ..cubicTo(4, 33, -26, 27, -30, 0)
    ..close();
  static final _head = Path()
    ..moveTo(-27, -3)
    ..cubicTo(-27, -43, 27, -43, 27, -3)
    ..quadraticBezierTo(27, 31, 0, 32)
    ..quadraticBezierTo(-27, 31, -27, -3)
    ..close();
}
