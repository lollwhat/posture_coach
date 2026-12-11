import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/speech/speaker.dart';
import '../../platform/speech/voice_listener.dart';
import '../onboarding/onboarding_controller.dart';

/// Hears voice commands during a run (D58), or `null` where this build has
/// none: `lib/main.dart` sets it on a phone; tests set a fake.
final voiceListenerProvider = Provider<VoiceListener?>((ref) => null);

/// Whether the app is speaking now, so its own voice is never taken as a
/// command (D58).
final speechActivityProvider = Provider<SpeechActivity>((ref) {
  final activity = SpeechActivity();
  ref.onDispose(activity.dispose);
  return activity;
});

/// The user's voice-command choice (D58): `null` until asked, then on or
/// off. Stored on the device; changed on the pause sheet.
final voiceCommandsProvider =
    AsyncNotifierProvider<VoiceCommandsController, bool?>(
      VoiceCommandsController.new,
    );

class VoiceCommandsController extends AsyncNotifier<bool?> {
  @override
  Future<bool?> build() =>
      ref.read(settingsRepositoryProvider).loadVoiceCommands();

  /// Turns voice commands [on] or off and stores the choice. If it cannot
  /// be stored, the choice still holds until the app closes.
  Future<void> choose(bool on) async {
    state = AsyncData(on);
    try {
      await ref.read(settingsRepositoryProvider).saveVoiceCommands(on);
    } on Object {
      // Kept for this session only.
    }
  }
}

/// Voice commands can be heard now: this build has a listener and the user
/// turned them on.
final voiceCommandsOnProvider = Provider<bool>(
  (ref) =>
      ref.watch(voiceListenerProvider) != null &&
      ref.watch(voiceCommandsProvider).value == true,
);
