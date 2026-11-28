import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/pose/live_pose_source.dart';
import '../../platform/pose/pose_source.dart';
import '../../platform/speech/speaker.dart';
import 'debug_thresholds.dart';

const _exerciseDir = 'assets/exercises';

/// The shipped exercise data (RE-3). Form-rule thresholds are exactly what
/// the JSON holds, except in a debug-threshold build
/// ([kDebugThresholdsEnabled]).
final exerciseTableProvider = FutureProvider<ExerciseTable>((ref) async {
  // Compile-time false in normal builds, so this branch is removed.
  final overrides = kDebugThresholdsEnabled
      ? parseDebugThresholds(kDebugThresholds)
      : const <String, Map<String, double>>{};
  final table = await ExerciseTable.load(
    await rootBundle.loadString('$_exerciseDir/rule_table.json'),
    (file) async {
      final source = await rootBundle.loadString('$_exerciseDir/$file');
      final forExercise = overrides[file.replaceFirst('.json', '')];
      if (forExercise == null) return source;
      return jsonEncode(
        applyDebugThresholds(
          jsonDecode(source) as Map<String, Object?>,
          forExercise,
        ),
      );
    },
  );
  for (final id in overrides.keys) {
    if (!table.exercises.containsKey(id)) {
      throw FormatException('DEBUG_THRESHOLDS: no exercise "$id"');
    }
  }
  return table;
});

/// Makes the pose source a coaching run owns. Overridden in tests.
final poseSourceFactoryProvider = Provider<PoseSource Function()>(
  (ref) => LivePoseSource.new,
);

/// Makes the speaker a coaching run owns. Overridden in tests.
final speakerFactoryProvider = Provider<Speaker Function()>(
  (ref) => TtsSpeaker.new,
);

/// Saves an O2 timing log (JSON text) on the device. Implemented only in
/// recording builds; see `devTimingLogSink` in `lib/app/dev_tools.dart`.
abstract interface class TimingLogSink {
  Future<void> save(String fileName, String json);
}

/// Where coaching runs save their O2 timing logs, or `null` for no timing
/// log. `null` unless `lib/main.dart` overrides it, which it does only in
/// recording builds (`kTimingLogEnabled`).
final timingLogSinkProvider = Provider<TimingLogSink?>((ref) => null);
