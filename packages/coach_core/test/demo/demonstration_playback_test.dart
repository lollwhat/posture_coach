import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

DemonstrationFrame _frame(int ms, Map<Joint, ImagePoint> points) =>
    DemonstrationFrame(
      time: Duration(milliseconds: ms),
      points: points,
    );

DemonstrationClip _clip(List<DemonstrationFrame> frames) => DemonstrationClip(
  exercise: 'wall_slide',
  cameraView: CameraView.front,
  imageWidth: 480,
  imageHeight: 640,
  sourceFixture: 'take.json',
  sourceRep: 1,
  minLikelihood: 0.5,
  frames: frames,
);

/// Four frames 40 ms apart: the loop is 160 ms.
final _four = _clip([
  for (final ms in [0, 40, 80, 120])
    _frame(ms, {Joint.nose: ImagePoint(100.0 + ms, 200)}),
]);

Duration _ms(int ms) => Duration(milliseconds: ms);

void main() {
  group('frameIndexAt', () {
    test('holds each frame until the next one', () {
      expect(_four.frameIndexAt(Duration.zero), 0);
      expect(_four.frameIndexAt(_ms(39)), 0);
      expect(_four.frameIndexAt(_ms(40)), 1);
      expect(_four.frameIndexAt(_ms(119)), 2);
      expect(_four.frameIndexAt(_ms(120)), 3);
    });

    test('holds the last frame one frame interval, then loops', () {
      expect(_four.frameInterval, _ms(40));
      expect(_four.loopLength, _ms(160));
      expect(_four.frameIndexAt(_ms(159)), 3);
      expect(_four.frameIndexAt(_ms(160)), 0);
      expect(_four.frameIndexAt(_ms(200)), 1);
      expect(_four.frameIndexAt(_ms(160 * 7 + 85)), 2);
    });

    test('treats a negative time as the start', () {
      expect(_four.frameIndexAt(_ms(-5)), 0);
    });

    test('a one-frame clip always shows its frame', () {
      final one = _clip([
        _frame(0, {Joint.nose: const ImagePoint(1, 1)}),
      ]);
      expect(one.loopLength, Duration.zero);
      expect(one.frameIndexAt(_ms(500)), 0);
    });
  });

  test('middleFrameIndex is the frame on screen at half the length', () {
    // Length 120 ms, half 60 ms: frame 1 (40 ms) is on screen.
    expect(_four.middleFrameIndex, 1);
  });

  group('croppedToFigure', () {
    final clip = _clip([
      _frame(0, {
        Joint.nose: const ImagePoint(100, 50),
        Joint.leftAnkle: const ImagePoint(140, 650), // below the image
      }),
      _frame(40, {Joint.rightWrist: const ImagePoint(60, 300)}),
    ]);

    test('cuts the image to the box round every point, with a margin', () {
      // Box x 60..140 (80), y 50..650 (600); margin 0.1 * 600 = 60.
      final c = clip.croppedToFigure(marginShare: 0.1);
      expect(c.imageWidth, 80 + 120);
      expect(c.imageHeight, 600 + 120);
      expect(c.frames[0].points[Joint.nose], const ImagePoint(100, 60));
      expect(c.frames[0].points[Joint.leftAnkle], const ImagePoint(140, 660));
      expect(c.frames[1].points[Joint.rightWrist], const ImagePoint(60, 310));
      expect(c.frames.map((f) => f.time), clip.frames.map((f) => f.time));
      expect(c.exercise, clip.exercise);
      expect(c.cameraView, clip.cameraView);
    });

    test('with no margin, the outermost points touch the edges', () {
      final c = clip.croppedToFigure(marginShare: 0);
      expect(c.imageWidth, 80);
      expect(c.imageHeight, 600);
      expect(c.frames[1].points[Joint.rightWrist]!.x, 0);
      expect(c.frames[0].points[Joint.nose]!.y, 0);
    });

    test('rounds the size up to whole pixels and is never empty', () {
      final one = _clip([
        _frame(0, {Joint.nose: const ImagePoint(10.2, 20.7)}),
      ]).croppedToFigure(marginShare: 0.5);
      expect(one.imageWidth, 1);
      expect(one.imageHeight, 1);
    });

    test('a clip with no points comes back unchanged', () {
      final empty = _clip([_frame(0, const {})]);
      expect(identical(empty.croppedToFigure(marginShare: 0.1), empty), isTrue);
    });

    test('refuses a negative or NaN margin', () {
      expect(
        () => clip.croppedToFigure(marginShare: -0.1),
        throwsArgumentError,
      );
      expect(
        () => clip.croppedToFigure(marginShare: double.nan),
        throwsArgumentError,
      );
    });
  });

  group('shipped clips', () {
    for (final id in ['wall_slide', 'split_squat']) {
      test('$id: the loop visits every frame in order, then wraps', () {
        final clip = DemonstrationClip.decode(
          File('../../assets/demos/$id.json').readAsStringSync(),
        );
        final seen = <int>[];
        final step = const Duration(milliseconds: 5);
        for (var t = Duration.zero; t < clip.loopLength; t += step) {
          final i = clip.frameIndexAt(t);
          if (seen.isEmpty || seen.last != i) seen.add(i);
        }
        expect(seen, List.generate(clip.frames.length, (i) => i));
        expect(clip.frameIndexAt(clip.loopLength), 0);
      });
    }
  });
}
