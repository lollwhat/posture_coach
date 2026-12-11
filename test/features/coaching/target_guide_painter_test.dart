import 'dart:math' as math;
import 'dart:ui';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/tokens.dart';
import 'package:posture_coach/features/coaching/target_guide_painter.dart';

/// A canvas that records the calls made on it (M11 painter test: a fake
/// canvas, not a golden, so the drawn geometry can be checked in numbers).
class _RecordingCanvas implements Canvas {
  final calls = <Invocation>[];

  Iterable<Invocation> named(String name) =>
      calls.where((c) => c.memberName == Symbol(name));

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation);
    return null;
  }
}

const _line = Color(0xFF3AAFCB);
const _reached = Color(0xFF000001);

/// 480 × 640 image in a 240 × 320 box: everything halves.
const _box = Size(240, 320);
final _frame = ValueNotifier<PoseFrame?>(
  PoseFrame(
    timestamp: Duration.zero,
    imageWidth: 480,
    imageHeight: 640,
    landmarks: {},
  ),
);

_RecordingCanvas _paint(
  TargetGuide? guide, {
  bool mirror = false,
  double? burst,
}) {
  final canvas = _RecordingCanvas();
  TargetGuidePainter(
    ValueNotifier(guide),
    _frame,
    mirrorDisplay: mirror,
    color: _line,
    reachedColor: _reached,
    burst: burst == null ? null : ValueNotifier(burst),
  ).paint(canvas, _box);
  return canvas;
}

/// The drawCircle calls of [canvas] as (centre, radius, paint).
List<(Offset, double, Paint)> _circles(_RecordingCanvas canvas) => [
  for (final c in canvas.named('drawCircle'))
    (
      c.positionalArguments[0] as Offset,
      c.positionalArguments[1] as double,
      c.positionalArguments[2] as Paint,
    ),
];

const _reachedLine = TargetLine(
  y: 200,
  left: 100,
  right: 300,
  current: 1.5,
  target: 1.35,
  reached: true,
);

Paint _paintOf(Invocation call) => call.positionalArguments.last as Paint;

const _lineGuide = TargetLine(
  y: 200,
  left: 100,
  right: 300,
  current: 1,
  target: 1.35,
  reached: false,
);

/// Thigh straight up from the knee, shin to the image's right.
const _arcGuide = TargetArc(
  vertex: ImagePoint(240, 320),
  from: ImagePoint(240, 160),
  to: ImagePoint(400, 320),
  current: 120,
  target: 110,
  reached: false,
);

TargetArc _arc({required bool reached}) => TargetArc(
  vertex: _arcGuide.vertex,
  from: _arcGuide.from,
  to: _arcGuide.to,
  current: reached ? 100 : 120,
  target: 110,
  reached: reached,
);

void main() {
  test('draws nothing without a guide', () {
    expect(_paint(null).calls, isEmpty);
  });

  test('draws nothing without a frame to size it', () {
    final canvas = _RecordingCanvas();
    TargetGuidePainter(
      ValueNotifier(_lineGuide),
      ValueNotifier(null),
      mirrorDisplay: false,
      color: _line,
      reachedColor: _reached,
    ).paint(canvas, _box);
    expect(canvas.calls, isEmpty);
  });

  group('wall slide line', () {
    test('is drawn in preview coordinates, clipped to the preview', () {
      final canvas = _paint(_lineGuide);
      final clip = canvas.named('clipRect').single;
      expect(clip.positionalArguments.first, Offset.zero & _box);
      expect(
        canvas.calls.indexOf(clip),
        lessThan(canvas.calls.indexOf(canvas.named('drawLine').single)),
      );
      final line = canvas.named('drawLine').single;
      expect(line.positionalArguments.take(2), [
        const Offset(50, 100),
        const Offset(150, 100),
      ]);
      expect(_paintOf(line).strokeWidth, Strokes.overlay);
      expect(_paintOf(line).color.toARGB32(), _line.toARGB32());
      expect(canvas.named('drawPath'), isEmpty, reason: 'no tick');
    });

    test('mirrored for the front camera', () {
      final line = _paint(_lineGuide, mirror: true).named('drawLine').single;
      expect(line.positionalArguments.take(2), [
        const Offset(190, 100),
        const Offset(90, 100),
      ]);
    });

    test('reached: thicker, reached colour and a tick', () {
      final canvas = _paint(
        const TargetLine(
          y: 200,
          left: 100,
          right: 300,
          current: 1.5,
          target: 1.35,
          reached: true,
        ),
      );
      final line = canvas.named('drawLine').single;
      expect(_paintOf(line).strokeWidth, Strokes.overlayReached);
      expect(_paintOf(line).color.toARGB32(), _reached.toARGB32());
      expect(canvas.named('drawPath'), hasLength(1));
    });
  });

  group('split squat arc', () {
    test('starts on the thigh and spans the target angle towards the shin', () {
      final canvas = _paint(_arcGuide);
      final arc = canvas.named('drawArc').single;
      final [rect, start, sweep, useCenter, paint] = arc.positionalArguments;
      // Knee at (120, 160) on screen; thigh 80 long, radius 0.45 of it.
      expect(
        rect,
        Rect.fromCircle(
          center: const Offset(120, 160),
          radius: 80 * TargetGuidePainter.arcRadiusShare,
        ),
      );
      expect(start as double, closeTo(-math.pi / 2, 1e-9)); // up the thigh
      expect(sweep as double, closeTo(110 * math.pi / 180, 1e-9));
      expect(useCenter, isFalse);
      expect((paint as Paint).strokeWidth, Strokes.overlay);
      // The ray marks the target angle, from the knee.
      final ray = canvas.named('drawLine').single;
      expect(ray.positionalArguments.first, const Offset(120, 160));
      final end = ray.positionalArguments[1] as Offset;
      final dir = (end - const Offset(120, 160)).direction;
      expect(dir, closeTo(-math.pi / 2 + 110 * math.pi / 180, 1e-9));
      expect(canvas.named('drawPath'), isEmpty);
    });

    test('mirrored, it still sweeps from the thigh towards the shin', () {
      final arc = _paint(_arcGuide, mirror: true).named('drawArc').single;
      expect(arc.positionalArguments[1] as double, closeTo(-math.pi / 2, 1e-9));
      expect(
        arc.positionalArguments[2] as double,
        closeTo(-110 * math.pi / 180, 1e-9),
      );
    });

    test('reached: thicker and a tick', () {
      final canvas = _paint(_arc(reached: true));
      expect(
        _paintOf(canvas.named('drawArc').single).strokeWidth,
        Strokes.overlayReached,
      );
      expect(canvas.named('drawPath'), hasLength(1));
    });

    group('a nearly straight leg takes its side from the facing side, so '
        'jitter cannot flip the arc', () {
      // Shin straight down from the knee: collinear with the thigh.
      const straight = TargetArc(
        vertex: ImagePoint(240, 320),
        from: ImagePoint(240, 160),
        to: ImagePoint(240, 480),
        current: 180,
        target: 110,
        reached: false,
      );
      // Jitter either way across the thigh line.
      TargetArc jittered(double dx) => TargetArc(
        vertex: straight.vertex,
        from: straight.from,
        to: ImagePoint(240 + dx, 480),
        current: 178,
        target: 110,
        reached: false,
      );
      double sweepOf(TargetArc g, {Side? side, bool mirror = false}) {
        final canvas = _RecordingCanvas();
        TargetGuidePainter(
          ValueNotifier(g),
          _frame,
          mirrorDisplay: mirror,
          nearSide: side,
          color: _line,
          reachedColor: _reached,
        ).paint(canvas, _box);
        return canvas.named('drawArc').single.positionalArguments[2] as double;
      }

      const sweep = 110 * math.pi / 180;
      test('left side to the camera: clockwise in the image', () {
        expect(sweepOf(straight, side: Side.left), closeTo(sweep, 1e-9));
        expect(sweepOf(jittered(3), side: Side.left), closeTo(sweep, 1e-9));
        expect(sweepOf(jittered(-3), side: Side.left), closeTo(sweep, 1e-9));
      });

      test('right side, or a mirrored display, flips it', () {
        expect(sweepOf(straight, side: Side.right), closeTo(-sweep, 1e-9));
        expect(
          sweepOf(straight, side: Side.left, mirror: true),
          closeTo(-sweep, 1e-9),
        );
      });

      test('a clearly bent knee still follows the shin', () {
        // _arcGuide bends to the image right: clockwise, even for a right
        // side whose straight-leg default is anticlockwise.
        expect(sweepOf(_arcGuide, side: Side.right), closeTo(sweep, 1e-9));
      });
    });

    test('a zero-length thigh draws nothing', () {
      final canvas = _paint(
        const TargetArc(
          vertex: ImagePoint(240, 320),
          from: ImagePoint(240, 320),
          to: ImagePoint(400, 320),
          current: 120,
          target: 110,
          reached: false,
        ),
      );
      expect(canvas.named('drawArc'), isEmpty);
      expect(canvas.named('drawLine'), isEmpty);
    });
  });

  group('target mode markers and burst (D61)', () {
    const ends = [Offset(50, 100), Offset(150, 100)];

    test('a line has a glowing ring marker at each end', () {
      final circles = _circles(_paint(_lineGuide));
      // Glow and ring at each end.
      expect(circles.map((c) => c.$1).toSet(), ends.toSet());
      expect(circles, hasLength(4));
      final rings = circles.where(
        (c) => c.$2 == TargetGuidePainter.markerRadius,
      );
      expect(rings, hasLength(2));
      for (final (_, _, paint) in rings) {
        expect(paint.style, PaintingStyle.stroke);
        expect(paint.color.toARGB32(), _line.toARGB32());
      }
    });

    test('reached: the markers fill and grow, not only change colour', () {
      final circles = _circles(_paint(_reachedLine));
      final markers = circles.where(
        (c) => c.$2 == TargetGuidePainter.markerReachedRadius,
      );
      expect(markers, hasLength(2));
      for (final (_, _, paint) in markers) {
        expect(paint.style, PaintingStyle.fill);
      }
      expect(
        circles.where((c) => c.$2 == TargetGuidePainter.markerRadius),
        isEmpty,
      );
    });

    test('an arc has one marker, at the end of the target ray', () {
      final canvas = _paint(_arcGuide);
      final rayEnd =
          canvas.named('drawLine').single.positionalArguments[1] as Offset;
      final circles = _circles(canvas);
      expect(circles, hasLength(2));
      for (final (centre, _, _) in circles) {
        expect(centre, rayEnd);
      }
    });

    test('no burst when it is not running, or with none given', () {
      for (final b in [null, 0.0, 1.0]) {
        expect(_circles(_paint(_reachedLine, burst: b)), hasLength(4));
      }
    });

    test('while running, each marker flashes and sends out a ring that '
        'grows and fades', () {
      // The burst's circles: all but each marker's fill and glow.
      final markerRadii = {
        TargetGuidePainter.markerReachedRadius,
        TargetGuidePainter.markerReachedRadius +
            TargetGuidePainter.glowWidth / 2,
      };
      List<(Offset, double, Paint)> burstOf(double t) => _circles(
        _paint(_reachedLine, burst: t),
      ).where((c) => !markerRadii.contains(c.$2)).toList();
      final early = burstOf(0.2);
      final late = burstOf(0.8);
      // Flash and ring at each end.
      expect(early, hasLength(4));
      expect(early.map((c) => c.$1).toSet(), ends.toSet());
      final earlyRing = early.firstWhere(
        (c) => c.$3.style == PaintingStyle.stroke,
      );
      final lateRing = late.firstWhere(
        (c) => c.$3.style == PaintingStyle.stroke,
      );
      expect(lateRing.$2, greaterThan(earlyRing.$2));
      expect(lateRing.$3.color.a, lessThan(earlyRing.$3.color.a));
      expect(
        earlyRing.$2,
        TargetGuidePainter.markerReachedRadius +
            TargetGuidePainter.burstReach * 0.2,
      );
    });

    test('the arc bursts at its marker', () {
      final canvas = _paint(_arc(reached: true), burst: 0.5);
      final rayEnd =
          canvas.named('drawLine').single.positionalArguments[1] as Offset;
      final circles = _circles(canvas);
      expect(circles, hasLength(4));
      expect(circles.map((c) => c.$1).toSet(), {rayEnd});
    });
  });
}
