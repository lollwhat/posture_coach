import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

void main() {
  const shoulder = Landmark(x: 120.5, y: 300, z: -12.25, likelihood: 0.98);
  const hip = Landmark(x: 130, y: 520.75, likelihood: 0.9);
  const faintWrist = Landmark(x: 40, y: 410, likelihood: 0.2);

  PoseFrame frame({Map<Joint, Landmark>? landmarks}) => PoseFrame(
    timestamp: const Duration(milliseconds: 1500),
    imageWidth: 720,
    imageHeight: 1280,
    landmarks:
        landmarks ??
        {
          Joint.leftShoulder: shoulder,
          Joint.leftHip: hip,
          Joint.rightWrist: faintWrist,
        },
  );

  group('Joint', () {
    test('covers the 33 ML Kit pose landmarks with unique names', () {
      expect(Joint.values, hasLength(33));
      expect(Joint.values.map((j) => j.name).toSet(), hasLength(33));
    });
  });

  group('Landmark', () {
    test('has value equality and consistent hashCode', () {
      const same = Landmark(x: 120.5, y: 300, z: -12.25, likelihood: 0.98);
      expect(same, equals(shoulder));
      expect(same.hashCode, shoulder.hashCode);
      expect(
        const Landmark(x: 120.5, y: 300, z: -12.25, likelihood: 0.5),
        isNot(equals(shoulder)),
      );
    });

    test('z defaults to 0', () {
      expect(hip.z, 0);
    });

    test('round-trips through JSON', () {
      final decoded = jsonDecode(jsonEncode(shoulder.toJson()));
      expect(Landmark.fromJson(decoded as Map<String, Object?>), shoulder);
    });

    test('accepts integer JSON numbers and missing z', () {
      expect(
        Landmark.fromJson({'x': 1, 'y': 2, 'likelihood': 1}),
        const Landmark(x: 1, y: 2, likelihood: 1),
      );
    });

    test('rejects malformed JSON with FormatException', () {
      expect(
        () => Landmark.fromJson({'x': '1', 'y': 2, 'likelihood': 1}),
        throwsFormatException,
      );
      expect(() => Landmark.fromJson({'x': 1, 'y': 2}), throwsFormatException);
    });
  });

  group('PoseFrame', () {
    test('landmark() returns confident landmarks', () {
      expect(frame().landmark(Joint.leftShoulder), shoulder);
    });

    test('landmark() returns null for missing joints', () {
      expect(frame().landmark(Joint.rightKnee), isNull);
    });

    test('landmark() returns null below the likelihood threshold', () {
      expect(frame().landmark(Joint.rightWrist), isNull);
      expect(
        frame().landmark(Joint.rightWrist, minLikelihood: 0.1),
        faintWrist,
      );
      expect(frame().landmark(Joint.leftHip, minLikelihood: 0.95), isNull);
    });

    test(
      'landmark() treats likelihood equal to the threshold as measurable',
      () {
        expect(frame().landmark(Joint.leftHip, minLikelihood: 0.9), hip);
      },
    );

    test(
      'landmark() returns null for non-finite likelihood or coordinates',
      () {
        final f = frame(
          landmarks: {
            Joint.nose: const Landmark(x: 1, y: 1, likelihood: double.nan),
            Joint.leftEar: const Landmark(x: double.nan, y: 1, likelihood: 1),
            Joint.rightEar: const Landmark(
              x: 1,
              y: double.infinity,
              likelihood: 1,
            ),
          },
        );
        expect(f.landmark(Joint.nose, minLikelihood: 0), isNull);
        expect(f.landmark(Joint.leftEar), isNull);
        expect(f.landmark(Joint.rightEar), isNull);
      },
    );

    test('landmarks map is unmodifiable and decoupled from the input', () {
      final input = {Joint.leftShoulder: shoulder};
      final f = frame(landmarks: input);
      input[Joint.leftHip] = hip;
      expect(f.landmarks, hasLength(1));
      expect(() => f.landmarks[Joint.leftHip] = hip, throwsUnsupportedError);
    });

    test('has value equality independent of map insertion order', () {
      final a = frame(
        landmarks: {Joint.leftShoulder: shoulder, Joint.leftHip: hip},
      );
      final b = frame(
        landmarks: {Joint.leftHip: hip, Joint.leftShoulder: shoulder},
      );
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(equals(frame(landmarks: {Joint.leftHip: hip}))));
      expect(
        a,
        isNot(
          equals(
            frame(landmarks: {Joint.leftShoulder: hip, Joint.leftHip: hip}),
          ),
        ),
      );
    });

    test('round-trips through JSON, keyed by joint name', () {
      final f = frame();
      final encoded = jsonEncode(f.toJson());
      final decoded = jsonDecode(encoded) as Map<String, Object?>;
      expect(decoded['timestampUs'], 1500000);
      expect(
        (decoded['landmarks'] as Map).keys,
        containsAll(['leftShoulder', 'leftHip', 'rightWrist']),
      );
      expect(PoseFrame.fromJson(decoded), f);
    });

    test('round-trips a JSON list of frames (fixture shape)', () {
      final frames = [frame(), frame(landmarks: {})];
      final decoded =
          jsonDecode(jsonEncode([for (final f in frames) f.toJson()])) as List;
      expect([
        for (final j in decoded) PoseFrame.fromJson(j as Map<String, Object?>),
      ], frames);
    });

    test('rejects unknown joints and malformed JSON with FormatException', () {
      final good = frame().toJson();
      expect(
        () => PoseFrame.fromJson({
          ...good,
          'landmarks': {'leftTail': shoulder.toJson()},
        }),
        throwsFormatException,
      );
      expect(
        () => PoseFrame.fromJson({...good, 'imageWidth': 720.0}),
        throwsFormatException,
      );
      expect(
        () => PoseFrame.fromJson({...good, 'landmarks': []}),
        throwsFormatException,
      );
      expect(
        () => PoseFrame.fromJson({
          ...good,
          'landmarks': {'nose': 1},
        }),
        throwsFormatException,
      );
    });
  });
}
