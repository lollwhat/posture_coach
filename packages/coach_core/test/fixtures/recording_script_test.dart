import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'format_error.dart';

void main() {
  Map<String, Object?> json() => {
    'id': 'split_squat_side_v1',
    'exercise': 'split_squat',
    'cameraView': 'side',
    'title': 'Split squat, side',
    'setup': 'Left side to the camera.',
    'segments': [
      {'reps': 5, 'fault': null, 'instruction': 'Good reps.'},
      {'reps': 3, 'fault': 'trunkLean', 'instruction': 'Lean forward.'},
      {'reps': 2, 'fault': 'partialDepth', 'instruction': 'Go half way.'},
    ],
  };

  test('parses and derives rep count and per-rep faults', () {
    final s = RecordingScript.fromJson(json());
    expect(s.cameraView, CameraView.side);
    expect(s.expectedRepCount, 10);
    expect(s.repFaults, [
      ...List.filled(5, null),
      ...List.filled(3, 'trunkLean'),
      'partialDepth',
      'partialDepth',
    ]);
  });

  test('round trips through JSON', () {
    expect(RecordingScript.fromJson(json()).toJson(), json());
  });

  test('a missing fault means a good rep', () {
    final j = json();
    (j['segments']! as List)[0] = {'reps': 1, 'instruction': 'Good.'};
    expect(RecordingScript.fromJson(j).segments.first.fault, isNull);
  });

  test('rejects empty segments and reps below 1', () {
    expect(
      () => RecordingScript.fromJson(json()..['segments'] = []),
      throwsA(formatError('"segments" is empty')),
    );
    final j = json();
    (j['segments']! as List)[0] = {'reps': 0, 'instruction': 'None.'};
    expect(
      () => RecordingScript.fromJson(j),
      throwsA(formatError('"reps" must be >= 1')),
    );
  });

  test('rejects ids, exercises and faults that are not identifiers', () {
    expect(
      () => RecordingScript.fromJson(json()..['id'] = 'Split Squat'),
      throwsA(formatError('"id" must match')),
    );
    expect(
      () => RecordingScript.fromJson(json()..['exercise'] = '../x'),
      throwsA(formatError('"exercise" must match')),
    );
    final j = json();
    (j['segments']! as List)[0] = {
      'reps': 1,
      'fault': 'trunk lean',
      'instruction': 'x',
    };
    expect(
      () => RecordingScript.fromJson(j),
      throwsA(formatError('"fault" must match')),
    );
  });

  test('rejects wrong types', () {
    expect(
      () => RecordingScript.fromJson(json()..['segments'] = 'none'),
      throwsA(formatError('"segments" must be a list')),
    );
    expect(
      () => RecordingScript.fromJson(json()..remove('title')),
      throwsA(formatError('"title" must be a string')),
    );
    final j = json();
    (j['segments']! as List)[0] = {'reps': '5', 'instruction': 'x'};
    expect(
      () => RecordingScript.fromJson(j),
      throwsA(formatError('"reps" must be an int')),
    );
  });
}
