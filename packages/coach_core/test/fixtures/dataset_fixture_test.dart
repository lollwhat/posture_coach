import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'format_error.dart';

// Fixtures converted from a public dataset (D50, sprint module D3): the
// optional `dataset` header block, labelled reps and the external camera.
// All data here is synthetic; no dataset landmarks are committed (D50(f)).
void main() {
  // Written by tool/datasets/rehab24_6/test_convert.py (repository root) from
  // synthetic input,
  // so the converter's output and this reader are checked against each other.
  const convertedPath =
      'test/fixtures/hand_made/rehab24_6_synthetic_squat_side.json';

  DatasetSource source({
    EvaluationSet set = EvaluationSet.heldOut,
    List<ExcludedRep> excluded = const [],
  }) => DatasetSource(
    name: 'REHAB24-6',
    citation: 'Synthetic test citation',
    licence: 'CC BY-NC 4.0',
    recordingId: 'PM_999',
    sourceCamera: 'Camera18',
    set: set,
    landmarkSource: 'synthetic',
    likelihoodMapping: 'likelihood = visibility',
    exerciseSubtype: 'front leg left',
    excludedReps: excluded,
  );

  RecordingScript script() => RecordingScript(
    id: 'rehab24_6_squat_side',
    exercise: 'squat',
    cameraView: CameraView.side,
    title: 'REHAB24-6 squat',
    setup: 'Dataset recording.',
    segments: [
      ScriptSegment(reps: 1, instruction: 'Correct.'),
      ScriptSegment(reps: 1, fault: 'incorrect', instruction: 'Incorrect.'),
    ],
  );

  FixtureHeader header({
    String subject = 'rehab24-6:4',
    FixtureCamera camera = FixtureCamera.external,
    DatasetSource? dataset,
    bool noDataset = false,
  }) => FixtureHeader(
    exercise: 'squat',
    cameraView: CameraView.side,
    camera: camera,
    device: 'dataset camera',
    os: 'n/a',
    recordedAt: DateTime.utc(2024),
    subject: subject,
    imageWidth: 1920,
    imageHeight: 1080,
    dataset: noDataset ? null : dataset ?? source(),
  );

  LabelledRep rep(int n, int startMs, int endMs, {bool correct = true}) =>
      LabelledRep(
        repetition: n,
        start: Duration(milliseconds: startMs),
        end: Duration(milliseconds: endMs),
        correct: correct,
      );

  PoseFrame frame(int ms) => PoseFrame(
    timestamp: Duration(milliseconds: ms),
    imageWidth: 1920,
    imageHeight: 1080,
    landmarks: const {
      Joint.leftKnee: Landmark(x: 900, y: 700, z: 0.1, likelihood: 0.9),
    },
  );

  PoseFixture fixture({List<LabelledRep>? reps}) => PoseFixture(
    header: header(
      dataset: source(
        excluded: [ExcludedRep(repetition: 3, reason: 'half-profile')],
      ),
    ),
    labels: FixtureLabels(
      script: script(),
      markers: const [],
      reps: reps ?? [rep(1, 0, 100), rep(2, 133, 200, correct: false)],
    ),
    frames: [frame(0), frame(100), frame(133), frame(200), frame(300)],
  );

  group('converter output file', () {
    late PoseFixture f;
    setUp(() => f = PoseFixture.decode(File(convertedPath).readAsStringSync()));

    test('loads with the dataset block, labelled reps and frames', () {
      final d = f.header.dataset!;
      expect(f.header.subject, matches(FixtureHeader.datasetSubjectPattern));
      expect(f.header.camera, FixtureCamera.external);
      expect(d.name, 'REHAB24-6');
      expect(d.licence, 'CC BY-NC 4.0');
      expect(d.set, isNotNull);
      expect(f.labels.reps, isNotEmpty);
      expect(f.frames, isNotEmpty);
      expect(f.labels.script.expectedRepCount, f.labels.reps.length);
      expect(f.labels.script.repFaults, [
        for (final r in f.labels.reps) r.correct ? null : 'incorrect',
      ]);
    });
  });

  group('round trip', () {
    test('encode then decode keeps the dataset block and reps', () {
      final f = fixture();
      final back = PoseFixture.decode(f.encode());
      expect(back.toJson(), f.toJson());
      expect(back.header.dataset!.set, EvaluationSet.heldOut);
      expect(back.header.dataset!.excludedReps.single.reason, 'half-profile');
      expect(back.labels.reps.map((r) => (r.repetition, r.correct)), [
        (1, true),
        (2, false),
      ]);
    });

    test('evaluation sets are written as "tuning" and "held-out"', () {
      for (final s in EvaluationSet.values) {
        final json = source(set: s).toJson();
        expect(json['set'], s == EvaluationSet.tuning ? 'tuning' : 'held-out');
        expect(DatasetSource.fromJson(json).set, s);
      }
    });

    test('a fixture without dataset data writes no new keys', () {
      final h = FixtureHeader(
        exercise: 'wall_slide',
        cameraView: CameraView.front,
        camera: FixtureCamera.front,
        device: 'd',
        os: 'o',
        recordedAt: DateTime.utc(2026),
        subject: 'developer',
        imageWidth: 1,
        imageHeight: 1,
      );
      expect(h.toJson().containsKey('dataset'), isFalse);
      final labels = FixtureLabels(script: script(), markers: const []);
      expect(labels.toJson().containsKey('reps'), isFalse);
    });

    test('trimmedAt keeps the dataset block and refuses to cut a rep', () {
      final t = fixture().trimmedAt(
        const Duration(milliseconds: 250),
        reason: 'test.',
      );
      expect(t.header.dataset!.toJson(), fixture().header.dataset!.toJson());
      expect(t.labels.reps.map((r) => r.repetition), [1, 2]);
      expect(
        () => fixture().trimmedAt(
          const Duration(milliseconds: 150),
          reason: 'test.',
        ),
        throwsArgumentError,
      );
    });
  });

  group('validation', () {
    test('accepts a dataset person id only with the dataset block', () {
      expect(header().subject, 'rehab24-6:4');
      expect(
        () => header(noDataset: true),
        throwsA(formatError('go together')),
      );
      expect(() => header(subject: 'P01'), throwsA(formatError('go together')));
    });

    test('the external camera goes with the dataset block only', () {
      expect(
        () => header(camera: FixtureCamera.front),
        throwsA(formatError('go together')),
      );
      expect(
        () => header(subject: 'developer', noDataset: true),
        throwsA(formatError('go together')),
      );
    });

    test('still rejects names and malformed dataset ids', () {
      for (final s in ['rehab24-6:', 'rehab24-6:Lee', 'REHAB24-6:3', 'x:3']) {
        expect(() => header(subject: s), throwsA(formatError('"subject"')));
      }
    });

    test('rejects reps out of order, overlapping or past the last frame', () {
      expect(
        () => fixture(reps: [rep(2, 0, 100), rep(1, 133, 200)]),
        throwsA(formatError('in order')),
      );
      expect(
        () => fixture(reps: [rep(1, 0, 150), rep(2, 133, 200)]),
        throwsA(formatError('not overlap')),
      );
      expect(
        () => fixture(reps: [rep(1, 0, 100), rep(2, 133, 301)]),
        throwsA(formatError('after the last frame')),
      );
    });

    test('rejects labelled reps that disagree with the script', () {
      expect(
        () => fixture(reps: [rep(1, 0, 100)]),
        throwsA(formatError('1 labelled reps but the script has 2')),
      );
    });

    test('rejects a rep that ends before it starts', () {
      expect(() => rep(1, 100, 99), throwsA(formatError('start <= end')));
      expect(() => rep(0, 0, 1), throwsA(formatError('"repetition"')));
    });

    test('rejects a malformed dataset block', () {
      final good = source().toJson();
      for (final (key, bad, message) in [
        ('set', 'test', 'Unknown evaluation set'),
        ('licence', '', '"licence" must not be empty'),
        ('citation', 3, '"citation" must be a string'),
        ('jointMapping', ['a'], '"jointMapping" must be a map'),
        (
          'excludedReps',
          [
            {'repetition': 1, 'reason': ''},
          ],
          '"reason" must not be empty',
        ),
      ]) {
        expect(
          () => DatasetSource.fromJson({...good, key: bad}),
          throwsA(formatError(message)),
          reason: key,
        );
      }
    });

    test('rejects malformed labelled reps in JSON', () {
      final json = fixture().toJson();
      final labels = json['labels']! as Map<String, Object?>;
      for (final bad in [
        'x',
        [
          {'repetition': 1, 'startUs': 0, 'endUs': 1, 'correct': 1},
        ],
      ]) {
        expect(
          () => PoseFixture.decode(
            jsonEncode({
              ...json,
              'labels': {...labels, 'reps': bad},
            }),
          ),
          throwsA(isA<FormatException>()),
        );
      }
    });
  });
}
