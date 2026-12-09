import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/recording/recording_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every bundled recording script loads and is labelled', () async {
    final scripts = await loadRecordingScripts(rootBundle);
    expect(scripts.map((s) => s.id), [
      'split_squat_side_v2',
      'squat_side_v1',
      'wall_slide_front_v1',
    ]);
    for (final s in scripts) {
      expect(s.expectedRepCount, greaterThan(0), reason: s.id);
      // Each script starts with good reps, then deliberate faults.
      expect(s.repFaults.first, isNull, reason: s.id);
      expect(s.repFaults.whereType<String>(), isNotEmpty, reason: s.id);
    }
  });
}
