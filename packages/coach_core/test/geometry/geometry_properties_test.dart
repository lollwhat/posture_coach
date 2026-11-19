/// Property tests for the 2D angle maths (PP-4).
///
/// `geometry_test.dart` checks hand-calculated vectors. These tests check
/// the same functions on thousands of generated point sets, including
/// collinear and coincident points, against properties any correct angle
/// must have: the result is `null` or a finite value in `[0, 180]` (never
/// NaN) and matches an independent `atan2` reference, and a joint angle does
/// not change when the points are moved, scaled, rotated or mirrored.
///
/// Generation uses a seeded [Random], so every run checks the same cases
/// and a failure names the case.
library;

import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

const _cases = 2000;
const _seeds = [1, 2, 3, 4];

/// Degrees. `acos` near 0 and 180 loses about 1e-6 degrees to rounding.
const _tolerance = 1e-5;

typedef _P = ({double x, double y});

Landmark _lm(_P p) => Landmark(x: p.x, y: p.y, likelihood: 1);

/// A pixel position, including off-image positions the detector can return.
_P _point(math.Random r) =>
    (x: r.nextDouble() * 3000 - 1000, y: r.nextDouble() * 3000 - 1000);

/// Three points: mostly independent, but a share are collinear (both
/// orders) or coincident, which is where `acos` rounding and zero-length
/// segments live.
(_P, _P, _P) _triple(math.Random r) {
  final a = _point(r), v = _point(r);
  switch (r.nextInt(6)) {
    case 0: // c on the line through v and a, either side of v
      final k = (r.nextDouble() * 4 - 2) * (r.nextBool() ? 1 : 1e-3);
      return (a, v, (x: v.x + k * (a.x - v.x), y: v.y + k * (a.y - v.y)));
    case 1: // c coincides with v
      return (a, v, v);
    case 2: // a coincides with v
      return (v, v, _point(r));
    case 3: // integer pixels, so exact collinearity and equality are common
      _P i() => (x: r.nextInt(5).toDouble(), y: r.nextInt(5).toDouble());
      return (i(), i(), i());
    default:
      return (a, v, _point(r));
  }
}

/// Independent reference: unsigned angle between the two segments from
/// `atan2(|cross|, dot)`, which is accurate near 0 and 180.
double? _refAngle(_P a, _P v, _P c) {
  final ax = a.x - v.x, ay = a.y - v.y, cx = c.x - v.x, cy = c.y - v.y;
  if ((ax == 0 && ay == 0) || (cx == 0 && cy == 0)) return null;
  return math.atan2((ax * cy - ay * cx).abs(), ax * cx + ay * cy) *
      180 /
      math.pi;
}

/// Reference tilt: angle of [from] → [to] against image-up `(0, -1)`.
double? _refTilt(_P from, _P to) {
  final dx = to.x - from.x, dy = to.y - from.y;
  if (dx == 0 && dy == 0) return null;
  return math.atan2(dx.abs(), -dy) * 180 / math.pi;
}

bool _inRange(double? d) => d == null || (d.isFinite && d >= 0 && d <= 180);

/// Segment lengths at least 1 px, so transforms cannot turn a short
/// segment into a zero-length one by rounding.
bool _solid(_P a, _P v, _P c) =>
    math.sqrt(math.pow(a.x - v.x, 2) + math.pow(a.y - v.y, 2)) >= 1 &&
    math.sqrt(math.pow(c.x - v.x, 2) + math.pow(c.y - v.y, 2)) >= 1;

void _forCases(void Function(math.Random r, String id) check) {
  for (final seed in _seeds) {
    final r = math.Random(seed);
    for (var i = 0; i < _cases; i++) {
      check(r, 'seed $seed case $i');
    }
  }
}

void main() {
  group('jointAngle', () {
    test('is null or a finite angle in [0, 180], never NaN', () {
      _forCases((r, id) {
        final (a, v, c) = _triple(r);
        final got = jointAngle(_lm(a), _lm(v), _lm(c));
        expect(_inRange(got), isTrue, reason: '$id: $a $v $c -> $got');
      });
    });

    test('is null exactly when a segment has zero length', () {
      _forCases((r, id) {
        final (a, v, c) = _triple(r);
        final got = jointAngle(_lm(a), _lm(v), _lm(c));
        final zero = (a.x == v.x && a.y == v.y) || (c.x == v.x && c.y == v.y);
        expect(got == null, zero, reason: '$id: $a $v $c -> $got');
      });
    });

    test('matches the atan2 reference', () {
      _forCases((r, id) {
        final (a, v, c) = _triple(r);
        final want = _refAngle(a, v, c);
        final got = jointAngle(_lm(a), _lm(v), _lm(c));
        if (want == null) return;
        expect(got, closeTo(want, _tolerance), reason: '$id: $a $v $c');
      });
    });

    test('is symmetric in its two end points', () {
      _forCases((r, id) {
        final (a, v, c) = _triple(r);
        final ac = jointAngle(_lm(a), _lm(v), _lm(c));
        final ca = jointAngle(_lm(c), _lm(v), _lm(a));
        expect(ca == null, ac == null, reason: id);
        if (ac != null) expect(ca, closeTo(ac, _tolerance), reason: id);
      });
    });

    test('does not change under translation, scaling, rotation or a '
        'horizontal mirror', () {
      _forCases((r, id) {
        final (a, v, c) = _triple(r);
        if (!_solid(a, v, c)) return;
        final want = jointAngle(_lm(a), _lm(v), _lm(c))!;
        final dx = r.nextDouble() * 2000 - 1000, dy = r.nextDouble() * 2000;
        final s = math.pow(10, r.nextDouble() * 4 - 2).toDouble();
        final th = r.nextDouble() * 2 * math.pi;
        final width = 200.0 + r.nextInt(2000);
        final transforms = <String, _P Function(_P)>{
          'translate': (p) => (x: p.x + dx, y: p.y + dy),
          'scale': (p) => (x: p.x * s, y: p.y * s),
          'rotate': (p) => (
            x: p.x * math.cos(th) - p.y * math.sin(th),
            y: p.x * math.sin(th) + p.y * math.cos(th),
          ),
          'mirror': (p) => (x: width - p.x, y: p.y),
        };
        for (final MapEntry(key: name, value: t) in transforms.entries) {
          final got = jointAngle(_lm(t(a)), _lm(t(v)), _lm(t(c)));
          expect(got, closeTo(want, _tolerance), reason: '$id $name');
        }
      });
    });
  });

  group('tiltFromVertical', () {
    test('is null or a finite angle in [0, 180] and matches the atan2 '
        'reference', () {
      _forCases((r, id) {
        final (from, to, _) = _triple(r);
        final got = tiltFromVertical(_lm(from), _lm(to));
        expect(_inRange(got), isTrue, reason: '$id: $from $to -> $got');
        final want = _refTilt(from, to);
        expect(got == null, want == null, reason: id);
        if (want != null) expect(got, closeTo(want, _tolerance), reason: id);
      });
    });
  });
}
