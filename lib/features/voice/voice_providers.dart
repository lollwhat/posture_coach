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
/// off. Stored on the device; changed on the pause sheet, the exercise
/// screen and the routine's Ready screen.
final voiceCommandsProvider =
    AsyncNotifierProvider<VoiceCommandsController, bool?>(
      VoiceCommandsController.new,
    );

class VoiceCommandsController extends AsyncNotifier<bool?> {
  /// Whether the user chose in this app session (the first-run question
  /// or a switch), rather than the choice coming from storage.
  var _chosenNow = false;

  @override
  Future<bool?> build() {
    // Invalidation after delete-all rebuilds the same notifier.
    _chosenNow = false;
    return ref.read(settingsRepositoryProvider).loadVoiceCommands();
  }

  /// Turns voice commands [on] or off and stores the choice. If it cannot
  /// be stored, the choice still holds until the app closes.
  Future<void> choose(bool on) async {
    _chosenNow = true;
    state = AsyncData(on);
    try {
      await ref.read(settingsRepositoryProvider).saveVoiceCommands(on);
    } on Object {
      // Kept for this session only.
    }
  }

  /// The phone could not start recognising speech on the device: voice
  /// commands are off for the rest of this app session. A yes given in
  /// this session ([justChosen], or a switch) stays stored, since a first
  /// start right after the permission prompts can fail where a later one
  /// works; a stored yes that fails again is stored as off (D58(a): a
  /// phone that cannot recognise on the device gets no voice commands).
  /// Returns whether the yes was kept.
  Future<bool> startFailed({bool justChosen = false}) async {
    final keep = justChosen || _chosenNow;
    state = const AsyncData(false);
    try {
      await ref.read(settingsRepositoryProvider).saveVoiceCommands(keep);
    } on Object {
      // Not stored: the stored choice stands.
    }
    return keep;
  }
}

/// Voice commands can be heard now: this build has a listener and the user
/// turned them on.
final voiceCommandsOnProvider = Provider<bool>((ref) {
  if (ref.watch(voiceListenerProvider) == null) return false;
  final choice = ref.watch(voiceCommandsProvider);
  // Riverpod can retain the old value while the cleared choice reloads.
  return choice is AsyncData<bool?> &&
      !choice.isLoading &&
      choice.value == true;
});
