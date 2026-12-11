import 'dart:async';

import 'package:posture_coach/platform/speech/voice_listener.dart';

/// A [VoiceListener] for tests (D58): what the phone hears is checked on the
/// iPhone, not here.
class FakeVoiceListener implements VoiceListener {
  VoiceAccess access = VoiceAccess.allowed;
  var prepared = 0;
  var listening = false;
  var forgets = 0;
  void Function(String words)? _onWords;

  @override
  Future<VoiceAccess> prepare() async {
    prepared++;
    return access;
  }

  @override
  Future<void> start(
    void Function(String words) onWords, {
    void Function()? onUnavailable,
  }) async {
    _onWords = onWords;
    _onUnavailable = onUnavailable;
    listening = true;
  }

  void Function()? _onUnavailable;

  /// The phone turns out not to recognise on the device.
  void unavailable() {
    listening = false;
    _onWords = null;
    _onUnavailable?.call();
  }

  /// While set, a stop lets go of the microphone only when it completes.
  Completer<void>? letGo;

  @override
  void forget() => forgets++;

  @override
  Future<void> stop() async {
    listening = false;
    _onWords = null;
    await letGo?.future;
  }

  void hear(String words) => _onWords?.call(words);
}
