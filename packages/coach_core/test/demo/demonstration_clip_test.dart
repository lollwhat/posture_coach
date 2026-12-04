import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

DemonstrationClip _clip({List<DemonstrationFrame>? frames}) =>
    DemonstrationClip(
      exercise: 'wall_slide',
      cameraView: CameraView.front,
      imageWidth: 720,
      imageHeight: 1280,
      sourceFixture: 'take.json',
      sourceRep: 2,
      minLikelihood: 0.5,
      frames:
          frames ??
          [
            DemonstrationFrame(
              time: Duration.zero,
              points: {
                Joint.leftShoulder: const ImagePoint(300.5, 400),
                Joint.nose: const ImagePoint(360, 250.1),
              },
            ),
            DemonstrationFrame(
              time: const Duration(milliseconds: 40),
              points: {Joint.leftShoulder: const ImagePoint(301, 399.9)},
            ),
          ],
    );

void main() {
  group('DemonstrationClip', () {
    test('round-trips through encode and decode', () {
      final clip = _clip();
      final back = DemonstrationClip.decode(clip.encode());
      expect(back.toJson(), clip.toJson());
      expect(back.exercise, 'wall_slide');
      expect(back.cameraView, CameraView.front);
      expect(back.sourceRep, 2);
      expect(back.frames[1].time, const Duration(milliseconds: 40));
      expect(back.frames[0].points[Joint.nose], const ImagePoint(360, 250.1));
      expect(back.duration, const Duration(milliseconds: 40));
    });

    test('encode writes one frame per line', () {
      final lines = _clip().encode().split('\n');
      expect(
        lines.where((l) => l.trimLeft().startsWith('{"timeUs"')),
        hasLength(2),
      );
    });

    test('stores no z and no likelihood', () {
      final frameLines = _clip()
          .encode()
          .split('\n')
          .where((l) => l.contains('"timeUs"'));
      for (final l in frameLines) {
        expect(l, isNot(contains('"z"')));
        expect(l, isNot(contains('likelihood')));
      }
    });

    test('toPoseFrame gives strong landmarks the painter draws', () {
      final f = _clip().frames.first.toPoseFrame(
        imageWidth: 720,
        imageHeight: 1280,
      );
      expect(f.landmark(Joint.leftShoulder)?.x, 300.5);
      expect(f.landmarks, hasLength(2));
    });

    test('rejects an empty clip, a late first frame and unordered times', () {
      expect(() => _clip(frames: []), throwsFormatException);
      expect(
        () => _clip(
          frames: [
            DemonstrationFrame(
              time: const Duration(milliseconds: 1),
              points: {},
            ),
          ],
        ),
        throwsFormatException,
      );
      expect(
        () => _clip(
          frames: [
            DemonstrationFrame(time: Duration.zero, points: {}),
            DemonstrationFrame(time: Duration.zero, points: {}),
          ],
        ),
        throwsFormatException,
      );
    });

    test('rejects non-finite points', () {
      expect(
        () => DemonstrationFrame(
          time: Duration.zero,
          points: {Joint.nose: const ImagePoint(double.nan, 1)},
        ),
        throwsFormatException,
      );
    });

    test('rejects an unsupported version, unknown joint and bad point', () {
      final json = _clip().toJson();
      expect(
        () => DemonstrationClip.fromJson({...json, 'formatVersion': 2}),
        throwsFormatException,
      );
      expect(() => DemonstrationClip.decode('not json'), throwsFormatException);
      Map<String, Object?> withFrame(Object frame) => {
        ...json,
        'frames': [frame],
      };
      expect(
        () => DemonstrationClip.fromJson(
          withFrame({
            'timeUs': 0,
            'points': {
              'tail': [1, 2],
            },
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => DemonstrationClip.fromJson(
          withFrame({
            'timeUs': 0,
            'points': {
              'nose': [1, 2, 3],
            },
          }),
        ),
        throwsFormatException,
      );
    });
  });
}
