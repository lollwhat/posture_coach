import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/pose/live_pose_source.dart';
import '../../platform/pose/pose_source.dart';
import '../../platform/speech/speaker.dart';
import '../voice/voice_providers.dart';
import 'debug_thresholds.dart';

bool get heartGuidance =>
    const bool.fromEnvironment('HEART_VOICE') &&
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.iOS;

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

/// The app's one text-to-speech engine (see [TtsSpeaker] for why one). It
/// tells [speechActivityProvider] when it speaks, and follows the
/// voice-command choice for its audio setup (D58).
final ttsSpeakerProvider = Provider<TtsSpeaker>((ref) {
  final speaker = TtsSpeaker(
    activity: ref.read(speechActivityProvider),
    heart: const bool.fromEnvironment('HEART_VOICE'),
  );
  ref.onDispose(speaker.close);
  ref.listen(
    voiceCommandsOnProvider,
    (_, on) => speaker.shareMicrophone(on),
    fireImmediately: true,
  );
  return speaker;
});

/// Makes the speaker a coaching run (or the voice replies) owns: a handle
/// on the one engine. Overridden in tests.
final speakerFactoryProvider = Provider<Speaker Function()>(
  (ref) =>
      () => ref.read(ttsSpeakerProvider).handle(),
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
