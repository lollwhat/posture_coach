import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';

/// Hand-made dataset fixtures for the D5 tests: a synthetic split squat
/// seen from the right, with REHAB24-6-style labels. No dataset landmarks
/// are committed (D50(f)); every frame here is generated.

Landmark _p(double x, double y, [double z = 0]) =>
    Landmark(x: x, y: y, z: z, likelihood: 1);

/// Near-right side view with the near knee bent to [kneeDeg]; the far leg
/// stays straight (as in `coaching_session_test.dart`).
PoseFrame sideFrame(int ms, double kneeDeg) {
  final r = (180 - kneeDeg) * math.pi / 180;
  return PoseFrame(
    timestamp: Duration(milliseconds: ms),
    imageWidth: 480,
    imageHeight: 640,
    landmarks: {
      Joint.nose: _p(330, 80),
      Joint.rightShoulder: _p(300, 100, -50),
      Joint.rightHip: _p(300, 300, -50),
      Joint.rightKnee: _p(300, 400, -50),
      Joint.rightAnkle: _p(
        300 + 100 * math.sin(r),
        400 + 100 * math.cos(r),
        -50,
      ),
      Joint.leftShoulder: _p(305, 100, 50),
      Joint.leftHip: _p(305, 300, 50),
      Joint.leftKnee: _p(305, 400, 50),
      Joint.leftAnkle: _p(305, 500, 50),
    },
  );
}

/// One performed rep: how deep it goes and how the dataset labels it.
/// [correct] `null` means the rep is performed but excluded from the labels
/// (e.g. half-profile, pre-registration section 8).
typedef PerformedRep = ({double bottom, bool? correct});

const frameMs = 33;
const _standMs = 900;
const _moveMs = 450;
const _holdMs = 300;

/// Frames for [reps], with the span of each rep's movement (first frame
/// leaving 170°, last frame back at 170°).
({List<PoseFrame> frames, List<(int, int)> spans}) performReps(
  List<PerformedRep> reps,
) {
  final frames = <PoseFrame>[];
  final spans = <(int, int)>[];
  var t = 0;
  void hold(double deg, int ms) {
    final until = t + ms;
    while (t < until) {
      frames.add(sideFrame(t, deg));
      t += frameMs;
    }
  }

  void move(double from, double to) {
    final until = t + _moveMs;
    final start = t;
    while (t < until) {
      final f = (t - start) / _moveMs;
      frames.add(sideFrame(t, from + (to - from) * f));
      t += frameMs;
    }
  }

  hold(170, _standMs);
  for (final r in reps) {
    final start = t;
    move(170, r.bottom);
    hold(r.bottom, _holdMs);
    move(r.bottom, 170);
    spans.add((start, t));
    hold(170, _standMs);
  }
  return (frames: frames, spans: spans);
}

/// The shipped split squat's data under the id `squat`, standing in for a
/// new exercise (E1–E4) in tool tests: `tune` and `screen` refuse dataset
/// fixtures for the existing exercises ([existingCueExercises]).
String newExerciseJson() {
  final json =
      jsonDecode(
            File('../../assets/exercises/split_squat.json').readAsStringSync(),
          )
          as Map<String, Object?>;
  return jsonEncode({...json, 'id': 'squat'});
}

DatasetSource datasetSource({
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
  likelihoodMapping: 'likelihood = 1 (synthetic)',
  excludedReps: excluded,
);

/// A split squat dataset fixture for person [person] with [reps] performed
/// in order. Labelled reps span their movement plus [labelPadMs] on each
/// side (dataset segment boundaries never match the app's exactly).
PoseFixture datasetSplitSquat({
  required int person,
  required EvaluationSet set,
  required List<PerformedRep> reps,
  String notes = '',
  int labelPadMs = 150,
  String exercise = 'split_squat',
}) {
  final performed = performReps(reps);
  final labelled = <LabelledRep>[];
  final excluded = <ExcludedRep>[];
  for (final (i, r) in reps.indexed) {
    final (s, e) = performed.spans[i];
    if (r.correct case final c?) {
      labelled.add(
        LabelledRep(
          repetition: i + 1,
          start: Duration(milliseconds: math.max(0, s - labelPadMs)),
          end: Duration(milliseconds: e + labelPadMs),
          correct: c,
        ),
      );
    } else {
      excluded.add(ExcludedRep(repetition: i + 1, reason: 'half-profile'));
    }
  }
  return PoseFixture(
    header: FixtureHeader(
      exercise: exercise,
      cameraView: CameraView.side,
      camera: FixtureCamera.external,
      device: 'dataset camera',
      os: 'n/a',
      recordedAt: DateTime.utc(2024),
      subject: 'rehab24-6:$person',
      imageWidth: 480,
      imageHeight: 640,
      notes: notes,
      dataset: datasetSource(set: set, excluded: excluded),
    ),
    labels: FixtureLabels(
      script: RecordingScript(
        id: 'rehab24_6_split_squat_side',
        exercise: exercise,
        cameraView: CameraView.side,
        title: 'REHAB24-6 lunge',
        setup: 'Dataset recording.',
        segments: [
          for (final l in labelled)
            ScriptSegment(
              reps: 1,
              fault: l.correct ? null : 'incorrect',
              instruction: l.correct ? 'Correct.' : 'Incorrect.',
            ),
        ],
      ),
      markers: const [],
      reps: labelled,
    ),
    frames: performed.frames,
  );
}
