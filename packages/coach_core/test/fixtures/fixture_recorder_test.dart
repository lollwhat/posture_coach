import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

void main() {
  const start = Duration(seconds: 10);
  const knee = Landmark(x: 1.5, y: 2.25, z: 0.5, likelihood: 0.42);

  PoseFrame pose(Duration at) => PoseFrame(
    timestamp: at,
    imageWidth: 480,
    imageHeight: 640,
    landmarks: const {Joint.leftKnee: knee},
  );

  void add(FixtureRecorder r, Duration at, {bool found = true}) => r.addFrame(
    capturedAt: at,
    frame: found ? pose(at) : null,
    imageWidth: 480,
    imageHeight: 640,
  );

  test('rebases frames and markers to the start of recording', () {
    final r = FixtureRecorder(startedAt: start);
    add(r, start);
    add(r, start + const Duration(milliseconds: 40));
    r.mark(start + const Duration(milliseconds: 35));
    expect(r.frames.map((f) => f.timestamp), [
      Duration.zero,
      const Duration(milliseconds: 40),
    ]);
    expect(r.markers, [const Duration(milliseconds: 35)]);
  });

  test('stores landmarks unchanged, including low likelihood ones', () {
    final r = FixtureRecorder(startedAt: start);
    add(r, start);
    expect(r.frames.single.landmarks, {Joint.leftKnee: knee});
  });

  test('stores a no-pose frame with no landmarks and the image size', () {
    final r = FixtureRecorder(startedAt: start);
    add(r, start, found: false);
    final f = r.frames.single;
    expect(f.landmarks, isEmpty);
    expect((f.imageWidth, f.imageHeight), (480, 640));
    expect((r.imageWidth, r.imageHeight), (480, 640));
    expect(r.framesWithPose, 0);
  });

  test('drops frames captured before start or after stop', () {
    final r = FixtureRecorder(startedAt: start);
    add(r, start - const Duration(milliseconds: 1));
    add(r, start + const Duration(seconds: 1));
    r.stop(start + const Duration(seconds: 2));
    add(r, start + const Duration(seconds: 2));
    add(r, start + const Duration(seconds: 3));
    r.mark(start + const Duration(seconds: 3));
    expect(r.frames.map((f) => f.timestamp), [
      const Duration(seconds: 1),
      const Duration(seconds: 2),
    ]);
    expect(r.markers, isEmpty);
    expect(r.stopped, isTrue);
  });

  test('keeps a frame in flight at stop and drops a repeated timestamp', () {
    final r = FixtureRecorder(startedAt: start);
    add(r, start + const Duration(milliseconds: 960));
    r.mark(start + const Duration(milliseconds: 990));
    r.stop(start + const Duration(seconds: 1));
    // Captured before stop, processed after it.
    add(r, start + const Duration(milliseconds: 995));
    add(r, start + const Duration(milliseconds: 995));
    expect(r.frames.map((f) => f.timestamp), [
      const Duration(milliseconds: 960),
      const Duration(milliseconds: 995),
    ]);
    expect(r.markers.single, lessThanOrEqualTo(r.frames.last.timestamp));
  });

  test('keeps the first stop time', () {
    final r = FixtureRecorder(startedAt: start)
      ..stop(start + const Duration(seconds: 1))
      ..stop(start + const Duration(seconds: 5));
    add(r, start + const Duration(seconds: 2));
    expect(r.frames, isEmpty);
  });

  test('throws if the image size changes mid-recording', () {
    final r = FixtureRecorder(startedAt: start);
    add(r, start);
    expect(
      () => r.addFrame(
        capturedAt: start,
        frame: null,
        imageWidth: 720,
        imageHeight: 1280,
      ),
      throwsStateError,
    );
  });

  test('output builds a valid fixture', () {
    final r = FixtureRecorder(startedAt: start);
    add(r, start);
    add(r, start + const Duration(milliseconds: 40), found: false);
    r.mark(start + const Duration(milliseconds: 20));
    final fixture = PoseFixture(
      header: FixtureHeader(
        exercise: 'split_squat',
        cameraView: CameraView.side,
        camera: FixtureCamera.front,
        device: 'iPhone17,4',
        os: 'iOS',
        recordedAt: DateTime.utc(2026, 10, 26),
        subject: 'developer',
        imageWidth: r.imageWidth!,
        imageHeight: r.imageHeight!,
      ),
      labels: FixtureLabels(
        script: RecordingScript(
          id: 's_v1',
          exercise: 'split_squat',
          cameraView: CameraView.side,
          title: 't',
          setup: 's',
          segments: [ScriptSegment(reps: 1, instruction: 'i')],
        ),
        markers: r.markers,
      ),
      frames: r.frames,
    );
    expect(PoseFixture.decode(fixture.encode()).frames, r.frames);
  });
}
