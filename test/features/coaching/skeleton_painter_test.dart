import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/features/coaching/pose_spike/skeleton_painter.dart';

void main() {
  const l = Landmark(x: 120, y: 160, likelihood: 1);

  test('scales upright image pixels to the preview box', () {
    expect(
      toPreview(
        l,
        imageWidth: 480,
        imageHeight: 640,
        box: const Size(360, 480),
        mirrorDisplay: false,
      ),
      const Offset(90, 120),
    );
  });

  test('mirrored display flips x only', () {
    expect(
      toPreview(
        l,
        imageWidth: 480,
        imageHeight: 640,
        box: const Size(360, 480),
        mirrorDisplay: true,
      ),
      const Offset(270, 120),
    );
  });

  group('palette', _groupB3);
}

/// A canvas that records the calls made on it.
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

Paint _paintOf(Invocation call) => call.positionalArguments.last as Paint;

/// A colour's RGB, ignoring alpha (faint landmarks) and float rounding in
/// [Paint.color].
int _rgb(Color c) => c.toARGB32() & 0xFFFFFF;

double _radiusOf(Invocation call) => call.positionalArguments[1] as double;

/// A frame with a left arm (shoulder, elbow, wrist).
final _arm = ValueNotifier<PoseFrame?>(
  PoseFrame(
    timestamp: Duration.zero,
    imageWidth: 480,
    imageHeight: 640,
    landmarks: {
      Joint.leftShoulder: Landmark(x: 200, y: 200, likelihood: 1),
      Joint.leftElbow: Landmark(x: 200, y: 300, likelihood: 1),
      Joint.leftWrist: Landmark(x: 200, y: 400, likelihood: 1),
    },
  ),
);

_RecordingCanvas _paintArm(SkeletonPalette palette, {Set<Joint>? ringed}) {
  final canvas = _RecordingCanvas();
  SkeletonPainter(
    _arm,
    mirrorDisplay: true,
    palette: palette,
    highlight: ringed == null ? null : ValueNotifier(ringed),
  ).paint(canvas, const Size(240, 320));
  return canvas;
}

void _groupB3() {
  final b3 = CoachColors.b3;

  test('coaching skeleton is B3: white bones, teal landmark rings on a dark '
      'fill (M11 PR 2)', () {
    final canvas = _paintArm(b3.skeleton);
    final bones = canvas.named('drawLine').map(_paintOf).toList();
    expect(bones, hasLength(2));
    for (final p in bones) {
      expect(_rgb(p.color), _rgb(b3.onCamera));
    }
    final circles = canvas.named('drawCircle').map(_paintOf).toList();
    final rings = circles.where((p) => p.style == PaintingStyle.stroke);
    final fills = circles.where((p) => p.style == PaintingStyle.fill);
    expect(rings, hasLength(3));
    expect(fills, hasLength(3));
    expect(rings.map((p) => _rgb(p.color)).toSet(), {_rgb(b3.overlayLine)});
    expect(fills.map((p) => _rgb(p.color)).toSet(), {_rgb(b3.camera)});
  });

  test('the FC-4 ring is amber and larger than a landmark, so it differs '
      'in shape as well as colour', () {
    final canvas = _paintArm(b3.skeleton, ringed: {Joint.leftElbow});
    final circles = canvas.named('drawCircle').toList();
    final amber = circles
        .where((c) => _rgb(_paintOf(c).color) == _rgb(b3.cueMarker))
        .toList();
    expect(amber, isNotEmpty);
    final landmarkRadius = circles
        .where((c) => _rgb(_paintOf(c).color) == _rgb(b3.overlayLine))
        .map(_radiusOf)
        .reduce((a, b) => a > b ? a : b);
    for (final c in amber) {
      expect(_radiusOf(c), greaterThanOrEqualTo(landmarkRadius * 2));
    }
    expect(
      HSVColor.fromColor(b3.skeleton.highlight).hue,
      inInclusiveRange(25, 50),
      reason: 'amber, never red or green',
    );
  });

  test('the dev screens keep a colour per side for the mirroring check', () {
    final dev = b3.dev.skeleton;
    expect(dev.left, isNot(dev.right));
    final canvas = _paintArm(dev);
    for (final p in canvas.named('drawLine').map(_paintOf)) {
      expect(_rgb(p.color), _rgb(dev.left));
    }
  });
}
