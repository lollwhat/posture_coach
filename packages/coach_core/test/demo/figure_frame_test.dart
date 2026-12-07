import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

Map<String, Object?> _json(String id) =>
    jsonDecode(File('../../assets/exercises/$id.json').readAsStringSync())
        as Map<String, Object?>;

ExerciseDefinition _exercise(String id) =>
    ExerciseDefinition.fromJson(_json(id));

/// A left-side frame whose knee angle (hip, knee, ankle) is [knee] degrees,
/// or with no ankle when [knee] is null (driver not measurable).
DemonstrationFrame _frame(int i, double? knee) {
  const hip = ImagePoint(100, 100);
  const k = ImagePoint(100, 200);
  final points = {Joint.leftHip: hip, Joint.leftKnee: k};
  if (knee != null) {
    final a = knee * math.pi / 180;
    points[Joint.leftAnkle] = ImagePoint(
      k.x + 100 * math.sin(a),
      k.y - 100 * math.cos(a),
    );
  }
  return DemonstrationFrame(
    time: Duration(milliseconds: 40 * i),
    points: points,
  );
}

DemonstrationClip _clip(List<double?> knees, {int? figureFrame}) =>
    DemonstrationClip(
      exercise: 'split_squat',
      cameraView: CameraView.side,
      imageWidth: 400,
      imageHeight: 400,
      sourceFixture: 'take.json',
      sourceRep: 1,
      minLikelihood: 0.5,
      figureFrame: figureFrame,
      frames: [for (final (i, k) in knees.indexed) _frame(i, k)],
    );

void main() {
  final splitSquat = _exercise('split_squat');

  group('figureFrameIndex', () {
    test('defaults to the frame furthest from the top level (decreasing)', () {
      // Split squat: knee angle decreases from top (129) to bottom (125).
      expect(figureFrameIndex(_clip([170, 120, 90, 130]), splitSquat), 2);
    });

    test('takes the first frame on a tie', () {
      expect(figureFrameIndex(_clip([170, 95, 95, 130]), splitSquat), 1);
    });

    test('skips frames where the driver cannot be measured', () {
      expect(figureFrameIndex(_clip([170, null, 100, 150]), splitSquat), 2);
    });

    test('falls back to the middle frame when nothing is measurable', () {
      final clip = _clip([null, null, null, null, null]);
      expect(figureFrameIndex(clip, splitSquat), clip.middleFrameIndex);
    });

    test('the clip\'s own figure frame wins over the default', () {
      expect(
        figureFrameIndex(
          _clip([170, 120, 90, 130], figureFrame: 3),
          splitSquat,
        ),
        3,
      );
    });

    test('an increasing driver counts upwards from the top', () {
      final wallSlide = _exercise('wall_slide');
      // Wrists above shoulders in shoulder widths: 1.0, 1.6, 1.2.
      DemonstrationFrame f(int i, double up) => DemonstrationFrame(
        time: Duration(milliseconds: 40 * i),
        points: {
          Joint.leftShoulder: const ImagePoint(300, 300),
          Joint.rightShoulder: const ImagePoint(200, 300),
          Joint.leftWrist: ImagePoint(320, 300 - 100 * up),
          Joint.rightWrist: ImagePoint(180, 300 - 100 * up),
        },
      );
      final clip = DemonstrationClip(
        exercise: 'wall_slide',
        cameraView: CameraView.front,
        imageWidth: 500,
        imageHeight: 500,
        sourceFixture: 'take.json',
        sourceRep: 1,
        minLikelihood: 0.5,
        frames: [f(0, 1.0), f(1, 1.6), f(2, 1.2)],
      );
      expect(figureFrameIndex(clip, wallSlide), 1);
    });

    test('a hold exercise uses the middle frame', () {
      final json = _json('split_squat')
        ..['rules'] = <Object?>[]
        ..['historyLabels'] = <String, Object?>{}
        ..remove('learn')
        ..['movement'] = {
          'type': 'hold',
          'driver': (_json('split_squat')['movement']! as Map)['driver'],
          'inPositionWhen': 'lessThan',
          'level': 120,
          'status': 'provisional',
          'source': 'test',
        };
      final hold = ExerciseDefinition.fromJson(json);
      final clip = _clip([170, 120, 90, 130, 150]);
      expect(figureFrameIndex(clip, hold), clip.middleFrameIndex);
    });

    for (final id in ['wall_slide', 'split_squat']) {
      test(
        '$id: the shipped clip\'s default frame is past the bottom level',
        () {
          final exercise = _exercise(id);
          final clip = DemonstrationClip.decode(
            File('../../assets/demos/$id.json').readAsStringSync(),
          ).croppedToFigure(marginShare: 0.05);
          final i = figureFrameIndex(clip, exercise);
          final rep = exercise.movement as RepCycle;
          final value = rep.driver.measure(
            clip.frames[i].toPoseFrame(
              imageWidth: clip.imageWidth,
              imageHeight: clip.imageHeight,
            ),
            MeasureContext(
              view: exercise.cameraView,
              nearSide: exercise.needsNearSide ? exercise.setup.nearSide : null,
            ),
          )!;
          final pastBottom = rep.direction == Direction.decreasing
              ? value <= rep.bottomLevel
              : value >= rep.bottomLevel;
          expect(pastBottom, isTrue, reason: '$id frame $i driver $value');
        },
      );
    }
  });

  group('figureFarSide', () {
    test('a side view greys the side away from the phone', () {
      expect(splitSquat.setup.nearSide, Side.left);
      expect(figureFarSide(splitSquat), Side.right);
    });

    test('a front view has no far side', () {
      expect(figureFarSide(_exercise('wall_slide')), isNull);
    });
  });

  group('DemonstrationClip.figureFrame', () {
    test('round-trips, and is left out of the file when absent', () {
      final named = _clip([170, 120, 90], figureFrame: 1);
      expect(DemonstrationClip.decode(named.encode()).figureFrame, 1);
      final plain = _clip([170, 120, 90]);
      expect(plain.encode(), isNot(contains('figureFrame')));
      expect(DemonstrationClip.decode(plain.encode()).figureFrame, isNull);
    });

    test('survives cropping', () {
      final clip = _clip([170, 120, 90], figureFrame: 2);
      expect(clip.croppedToFigure(marginShare: 0.1).figureFrame, 2);
    });

    test('rejects an index outside the frames', () {
      expect(() => _clip([170, 120], figureFrame: 2), throwsFormatException);
      expect(() => _clip([170, 120], figureFrame: -1), throwsFormatException);
    });

    test('rejects a non-integer index in a file', () {
      final json = _clip([170, 120]).toJson()..['figureFrame'] = 'one';
      expect(() => DemonstrationClip.fromJson(json), throwsFormatException);
    });
  });
}
