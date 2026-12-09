import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'exercise_test.dart' show exerciseJson;

Landmark _p(double x, double y) => Landmark(x: x, y: y, likelihood: 1);

/// Front view, facing the camera: the left knee straight (180 degrees),
/// the right knee bent to 90 degrees.
final _legs = PoseFrame(
  timestamp: Duration.zero,
  imageWidth: 480,
  imageHeight: 640,
  landmarks: {
    Joint.leftShoulder: _p(300, 100),
    Joint.rightShoulder: _p(200, 100),
    Joint.leftHip: _p(290, 300),
    Joint.rightHip: _p(210, 300),
    Joint.leftKnee: _p(290, 420),
    Joint.leftAnkle: _p(290, 540),
    Joint.rightKnee: _p(210, 420),
    Joint.rightAnkle: _p(330, 420),
  },
);

/// [exerciseJson] with its driver on [side] and, if given, [coachedSides].
ExerciseDefinition _exercise({
  String view = 'front',
  String side = 'coached',
  List<String>? coachedSides,
  String? nearSide,
}) => ExerciseDefinition.fromJson({
  ...exerciseJson(view: view, side: side),
  'coachedSides': ?coachedSides,
  if (nearSide != null) 'setup': {'nearSide': nearSide, 'steps': <String>[]},
});

/// R6: an exercise coached on both sides (D53) names its coached sides,
/// and its rules read the side being coached.
void main() {
  group('side selectors coached and uncoached', () {
    test('resolve through the coached side, in any view', () {
      final front = MeasureContext(
        view: CameraView.front,
        coachedSide: Side.right,
      );
      expect(front.resolve(SideSelector.coached), Side.right);
      expect(front.resolve(SideSelector.uncoached), Side.left);
    });

    test('in a side view the coached side is the near side', () {
      final side = MeasureContext(view: CameraView.side, nearSide: Side.right);
      expect(side.coachedSide, Side.right);
      expect(side.resolve(SideSelector.coached), Side.right);
      expect(
        () => MeasureContext(
          view: CameraView.side,
          nearSide: Side.right,
          coachedSide: Side.left,
        ),
        throwsArgumentError,
      );
    });

    test('without a coached side they cannot be resolved', () {
      final front = MeasureContext(view: CameraView.front);
      expect(() => front.resolve(SideSelector.coached), throwsStateError);
    });

    test('parse from exercise files', () {
      expect(SideSelector.fromName('coached'), SideSelector.coached);
      expect(SideSelector.fromName('uncoached'), SideSelector.uncoached);
      final m = Measurement.fromJson({
        'type': 'jointAngle',
        'points': ['hip', 'knee', 'ankle'],
        'side': 'coached',
      });
      expect(m.usesCoachedSide, isTrue);
      expect(m.usesNearOrFar, isFalse);
    });
  });

  group('coachedSides in an exercise file', () {
    test('defaults to the left side, as the split squat has it (D29)', () {
      final e = _exercise(side: 'left');
      expect(e.coachedSides, [Side.left]);
      expect(e.declaresCoachedSides, isFalse);
    });

    test('names both sides, left first', () {
      final e = _exercise(coachedSides: ['left', 'right']);
      expect(e.coachedSides, [Side.left, Side.right]);
      expect(e.declaresCoachedSides, isTrue);
      expect(e.needsCoachedSide, isTrue);
    });

    test('rejects any other list', () {
      for (final sides in [
        <String>[],
        ['right'],
        ['right', 'left'],
        ['left', 'left'],
        ['left', 'right', 'left'],
      ]) {
        expect(
          () => _exercise(coachedSides: sides),
          throwsFormatException,
          reason: '$sides',
        );
      }
      expect(() => _exercise(coachedSides: ['middle']), throwsFormatException);
    });

    test('a rule may read the coached side only if the file names the '
        'coached sides', () {
      expect(() => _exercise(), throwsFormatException);
    });

    test('a side view starts with its near side', () {
      expect(
        _exercise(
          view: 'side',
          side: 'near',
          coachedSides: ['left', 'right'],
          nearSide: 'left',
        ).coachedSides.first,
        Side.left,
      );
      expect(
        () => _exercise(
          view: 'side',
          side: 'near',
          coachedSides: ['left', 'right'],
          nearSide: 'right',
        ),
        throwsFormatException,
      );
      // A side view that names no coached sides may face either way.
      expect(
        _exercise(view: 'side', side: 'near', nearSide: 'right').setup.nearSide,
        Side.right,
      );
    });
  });

  group('a session reads the side being coached', () {
    final exercise = _exercise(coachedSides: ['left', 'right']);

    test('left, then right, from the same frame', () {
      final left = CoachingSession(exercise: exercise, coachedSide: Side.left);
      final right = CoachingSession(
        exercise: exercise,
        coachedSide: Side.right,
      );
      expect(left.addFrame(_legs).driver, closeTo(180, 0.5));
      expect(right.addFrame(_legs).driver, closeTo(90, 0.5));
    });

    test('needs the coached side when a rule reads it', () {
      expect(() => CoachingSession(exercise: exercise), throwsArgumentError);
    });

    test('in a side view, from the near side', () {
      final side = _exercise(
        view: 'side',
        side: 'near',
        coachedSides: ['left', 'right'],
      );
      final session = CoachingSession(exercise: side, nearSide: Side.right);
      expect(session.context.coachedSide, Side.right);
    });
  });
}
