import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'format_error.dart';

void main() {
  const handMadePath = 'test/fixtures/hand_made/wall_slide_front_tiny.json';

  RecordingScript script({
    String exercise = 'wall_slide',
    CameraView view = CameraView.front,
  }) => RecordingScript(
    id: 'test_v1',
    exercise: exercise,
    cameraView: view,
    title: 'Test',
    setup: 'Face the camera.',
    segments: [
      ScriptSegment(reps: 2, instruction: 'Good reps.'),
      ScriptSegment(reps: 1, fault: 'trunkLean', instruction: 'Lean.'),
    ],
  );

  FixtureHeader header({
    String subject = 'developer',
    String exercise = 'wall_slide',
    CameraView view = CameraView.front,
  }) => FixtureHeader(
    exercise: exercise,
    cameraView: view,
    camera: FixtureCamera.rear,
    device: 'iPhone17,4',
    os: 'iOS 27.0.1',
    recordedAt: DateTime.utc(2026, 10, 26, 9, 30),
    subject: subject,
    imageWidth: 480,
    imageHeight: 640,
    notes: 'Room light, 2 m.',
  );

  PoseFrame frame(int ms, {int width = 480, bool pose = true}) => PoseFrame(
    timestamp: Duration(milliseconds: ms),
    imageWidth: width,
    imageHeight: 640,
    landmarks: pose
        ? const {
            Joint.leftKnee: Landmark(
              x: 210.125,
              y: 400.5,
              z: -3,
              likelihood: 0.875,
            ),
          }
        : const {},
  );

  PoseFixture fixture({List<PoseFrame>? frames}) => PoseFixture(
    header: header(),
    labels: FixtureLabels(
      script: script(),
      markers: const [Duration(milliseconds: 30), Duration(milliseconds: 70)],
    ),
    frames: frames ?? [frame(0), frame(40, pose: false), frame(80)],
  );

  group('hand-made fixture file', () {
    late PoseFixture f;
    setUp(() => f = PoseFixture.decode(File(handMadePath).readAsStringSync()));

    test('loads header, labels and frames', () {
      expect(f.header.exercise, 'wall_slide');
      expect(f.header.cameraView, CameraView.front);
      expect(f.header.camera, FixtureCamera.front);
      expect(f.header.recordedAt, DateTime.utc(2026, 10, 26, 9));
      expect(f.header.subject, 'developer');
      expect((f.header.imageWidth, f.header.imageHeight), (480, 640));
      expect(f.frames, hasLength(4));
      expect(f.duration, const Duration(milliseconds: 120));
      expect(f.framesWithPose, 3);
      expect(
        f.frames[0].landmarks[Joint.leftShoulder],
        const Landmark(x: 300.5, y: 200.25, z: -10, likelihood: 0.99),
      );
      // z is optional in landmark JSON.
      expect(f.frames[1].landmarks[Joint.leftAnkle]!.z, 0);
      expect(f.labels.markers, const [
        Duration(milliseconds: 40),
        Duration(milliseconds: 120),
      ]);
    });

    test('labels give expected rep count and faults per rep', () {
      expect(f.labels.script.expectedRepCount, 3);
      expect(f.labels.script.repFaults, [
        null,
        'unevenElbowHeight',
        'unevenElbowHeight',
      ]);
    });

    test('keeps a no-pose frame as a frame with no landmarks', () {
      expect(f.frames[2].landmarks, isEmpty);
      expect(f.frames[2].timestamp, const Duration(milliseconds: 80));
    });
  });

  group('round trip', () {
    test('encode then decode gives equal data', () {
      final original = fixture();
      final decoded = PoseFixture.decode(original.encode());
      expect(decoded.toJson(), original.toJson());
      expect(decoded.frames, original.frames);
    });

    test('encode writes one frame per line and is valid JSON', () {
      final text = fixture().encode();
      expect(jsonDecode(text), isA<Map<String, Object?>>());
      final frameLines = text
          .split('\n')
          .where((l) => l.trimLeft().startsWith('{"timestampUs"'));
      expect(frameLines, hasLength(3));
    });

    test('encodes a fixture with no frames', () {
      final f = fixture(frames: []);
      expect(PoseFixture.decode(f.encode()).frames, isEmpty);
      expect(f.duration, Duration.zero);
    });

    test('recordedAt is stored in UTC', () {
      final local = DateTime(2026, 10, 26, 17, 30);
      final h = FixtureHeader.fromJson({
        ...header().toJson(),
        'recordedAt': FixtureHeader(
          exercise: 'wall_slide',
          cameraView: CameraView.front,
          camera: FixtureCamera.front,
          device: 'd',
          os: 'o',
          recordedAt: local,
          subject: 'P01',
          imageWidth: 1,
          imageHeight: 1,
        ).recordedAt.toIso8601String(),
      });
      expect(h.recordedAt.isUtc, isTrue);
      expect(h.recordedAt, local.toUtc());
    });
  });

  group('trimmedAt', () {
    test('keeps the frames and markers up to end, unchanged', () {
      final f = fixture();
      final t = f.trimmedAt(
        const Duration(milliseconds: 40),
        reason: 'walked to phone.',
      );
      expect(t.frames, f.frames.take(2).toList());
      expect(t.labels.markers, [const Duration(milliseconds: 30)]);
      expect(t.labels.script.toJson(), f.labels.script.toJson());
      expect(
        t.header.notes,
        'Room light, 2 m. Trimmed after 0.04 s (was 0.08 s): walked to phone.',
      );
      expect(t.header.recordedAt, f.header.recordedAt);
    });

    test('rejects an end that is negative or cuts nothing', () {
      final f = fixture();
      for (final end in [
        const Duration(milliseconds: -1),
        const Duration(milliseconds: 80),
        const Duration(seconds: 1),
      ]) {
        expect(
          () => f.trimmedAt(end, reason: 'x'),
          throwsArgumentError,
          reason: '$end',
        );
      }
    });
  });

  group('version check', () {
    Map<String, Object?> json() => fixture().toJson();

    test('rejects a missing formatVersion', () {
      expect(
        () => PoseFixture.fromJson(json()..remove('formatVersion')),
        throwsA(formatError('missing "formatVersion"')),
      );
    });

    test('rejects a newer formatVersion', () {
      expect(
        () => PoseFixture.fromJson(json()..['formatVersion'] = 2),
        throwsA(formatError('unsupported formatVersion 2')),
      );
    });

    test('rejects a non-int formatVersion', () {
      expect(
        () => PoseFixture.fromJson(json()..['formatVersion'] = '1'),
        throwsA(formatError('must be an int')),
      );
    });
  });

  group('malformed input', () {
    Map<String, Object?> json() => fixture().toJson();

    test('rejects text that is not JSON', () {
      expect(
        () => PoseFixture.decode('{"formatVersion": 1,'),
        throwsA(formatError('not valid JSON')),
      );
    });

    test('rejects a top level that is not a map', () {
      expect(
        () => PoseFixture.decode('[]'),
        throwsA(formatError('top level must be a map')),
      );
    });

    test('names the bad frame', () {
      final j = json();
      (j['frames']! as List)[1] = {'timestampUs': 'soon'};
      expect(() => PoseFixture.fromJson(j), throwsA(formatError('frame 1:')));
    });

    test('rejects an unknown joint in a frame', () {
      final j = json();
      (j['frames']! as List)[0] = {
        ...frame(0).toJson(),
        'landmarks': {
          'leftToe': {'x': 1, 'y': 2, 'likelihood': 0.5},
        },
      };
      expect(
        () => PoseFixture.fromJson(j),
        throwsA(formatError('Unknown joint "leftToe"')),
      );
    });

    test('rejects a missing header, labels or frames', () {
      for (final key in ['header', 'labels', 'frames']) {
        expect(
          () => PoseFixture.fromJson(json()..remove(key)),
          throwsA(formatError('"$key"')),
          reason: key,
        );
      }
    });

    test('rejects an unknown camera or camera view', () {
      final h = header().toJson();
      expect(
        () => FixtureHeader.fromJson({...h, 'camera': 'side'}),
        throwsA(formatError('Unknown camera "side"')),
      );
      expect(
        () => FixtureHeader.fromJson({...h, 'cameraView': 'back'}),
        throwsA(formatError('Unknown camera view "back"')),
      );
    });

    test('rejects a recordedAt that is not UTC ISO 8601', () {
      final h = header().toJson();
      for (final bad in ['yesterday', '2026-10-26T09:00:00']) {
        expect(
          () => FixtureHeader.fromJson({...h, 'recordedAt': bad}),
          throwsA(formatError('"recordedAt"')),
          reason: bad,
        );
      }
    });

    test('rejects non-int markers', () {
      final j = json();
      (j['labels']! as Map<String, Object?>)['markerTimestampsUs'] = [1.5];
      expect(
        () => PoseFixture.fromJson(j),
        throwsA(formatError('"markerTimestampsUs" must hold ints')),
      );
    });
  });

  group('validation', () {
    test('accepts developer and anonymous codes, rejects names', () {
      expect(header(subject: 'P01').subject, 'P01');
      expect(header(subject: 'EV123').subject, 'EV123');
      for (final bad in ['Lee', 'lee chen', 'Developer', 'P', '01', '']) {
        expect(
          () => header(subject: bad),
          throwsA(formatError('never a name')),
          reason: bad,
        );
      }
    });

    test('rejects decreasing or negative frame timestamps', () {
      expect(
        () => fixture(frames: [frame(40), frame(0)]),
        throwsA(formatError('frame 1 timestamp')),
      );
      expect(
        () => fixture(frames: [frame(-1)]),
        throwsA(formatError('frame 0 timestamp')),
      );
    });

    test('rejects equal consecutive timestamps', () {
      expect(
        () => fixture(frames: [frame(0), frame(0)]),
        throwsA(formatError('frame 1 timestamp')),
      );
    });

    test('rejects a frame whose image size differs from the header', () {
      expect(
        () => fixture(frames: [frame(0), frame(40, width: 720)]),
        throwsA(formatError('frame 1 image 720x640')),
      );
    });

    test('rejects decreasing or negative markers', () {
      for (final markers in [
        [const Duration(seconds: 2), const Duration(seconds: 1)],
        [const Duration(microseconds: -1)],
      ]) {
        expect(
          () => FixtureLabels(script: script(), markers: markers),
          throwsA(formatError('non-decreasing')),
        );
      }
    });

    test('rejects a script for another exercise or view', () {
      expect(
        () => PoseFixture(
          header: header(),
          labels: FixtureLabels(
            script: script(exercise: 'split_squat'),
            markers: const [],
          ),
          frames: const [],
        ),
        throwsA(formatError('does not match header exercise')),
      );
      expect(
        () => PoseFixture(
          header: header(),
          labels: FixtureLabels(
            script: script(view: CameraView.side),
            markers: const [],
          ),
          frames: const [],
        ),
        throwsA(formatError('does not match header camera view')),
      );
    });

    test('rejects a non-positive image size', () {
      expect(
        () => FixtureHeader.fromJson({...header().toJson(), 'imageWidth': 0}),
        throwsA(formatError('image size must be positive')),
      );
    });

    test('frames are unmodifiable', () {
      expect(() => fixture().frames.add(frame(100)), throwsUnsupportedError);
    });
  });
}
