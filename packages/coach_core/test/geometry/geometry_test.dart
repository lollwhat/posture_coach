import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

Landmark p(double x, double y) => Landmark(x: x, y: y, likelihood: 1);

void main() {
  group('jointAngle (PP-4, hand-calculated)', () {
    test('right angle', () {
      expect(jointAngle(p(10, 0), p(0, 0), p(0, 10)), closeTo(90, 1e-9));
    });

    test('straight limb is 180, folded is 0', () {
      expect(jointAngle(p(-5, 0), p(0, 0), p(7, 0)), closeTo(180, 1e-9));
      expect(jointAngle(p(5, 0), p(0, 0), p(9, 0)), closeTo(0, 1e-6));
    });

    test('45 and 135 degrees', () {
      expect(jointAngle(p(1, 0), p(0, 0), p(1, 1)), closeTo(45, 1e-9));
      expect(jointAngle(p(1, 0), p(0, 0), p(-1, 1)), closeTo(135, 1e-9));
    });

    test('3-4-5 triangle: angle opposite the 3 side is atan(3/4)', () {
      // Vertex at (0, 0), arms to (4, 0) and (4, 3).
      final expected = math.atan2(3, 4) * 180 / math.pi; // 36.87
      expect(jointAngle(p(4, 0), p(0, 0), p(4, 3)), closeTo(expected, 1e-9));
    });

    test('knee at 100 degrees from pixel coordinates', () {
      // Hip straight above the knee, ankle rotated 100 degrees from it.
      final r = 100 * math.pi / 180;
      final knee = p(200, 300);
      final hip = p(200, 200);
      final ankle = p(200 + 100 * math.sin(r), 300 - 100 * math.cos(r));
      expect(jointAngle(hip, knee, ankle), closeTo(100, 1e-9));
    });

    test('order of the outer points does not matter', () {
      expect(
        jointAngle(p(3, 1), p(0, 0), p(-2, 5)),
        closeTo(jointAngle(p(-2, 5), p(0, 0), p(3, 1))!, 1e-12),
      );
    });

    test('null when a landmark is missing or a segment has zero length', () {
      expect(jointAngle(null, p(0, 0), p(1, 1)), isNull);
      expect(jointAngle(p(0, 0), p(0, 0), p(1, 1)), isNull);
      expect(jointAngle(p(1, 1), p(0, 0), p(0, 0)), isNull);
    });
  });

  group('tiltFromVertical', () {
    test('up, level, down (image y increases downwards)', () {
      expect(tiltFromVertical(p(0, 10), p(0, 0)), closeTo(0, 1e-9));
      expect(tiltFromVertical(p(0, 0), p(10, 0)), closeTo(90, 1e-9));
      expect(tiltFromVertical(p(0, 0), p(-10, 0)), closeTo(90, 1e-9));
      expect(tiltFromVertical(p(0, 0), p(0, 10)), closeTo(180, 1e-9));
    });

    test('30 degrees forward or back reads the same', () {
      final dx = math.sin(math.pi / 6) * 100, dy = math.cos(math.pi / 6) * 100;
      expect(tiltFromVertical(p(0, 0), p(dx, -dy)), closeTo(30, 1e-9));
      expect(tiltFromVertical(p(0, 0), p(-dx, -dy)), closeTo(30, 1e-9));
    });

    test('null when missing or zero length', () {
      expect(tiltFromVertical(p(1, 1), null), isNull);
      expect(tiltFromVertical(p(1, 1), p(1, 1)), isNull);
    });
  });

  group('distance and heightAbove', () {
    test('3-4-5', () => expect(distance(p(1, 1), p(4, 5)), 5));
    test('heightAbove is positive when the second point is higher', () {
      expect(heightAbove(p(0, 100), p(50, 60)), 40);
      expect(heightAbove(p(0, 60), p(50, 100)), -40);
    });
    test('null when missing', () {
      expect(distance(null, p(0, 0)), isNull);
      expect(heightAbove(p(0, 0), null), isNull);
    });
  });
}
