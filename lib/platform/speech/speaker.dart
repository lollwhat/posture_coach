import 'package:flutter_tts/flutter_tts.dart';

/// Speaks short prompts aloud, so a person away from the screen knows what
/// is happening.
abstract interface class Speaker {
  Future<void> say(String text);
  Future<void> dispose();
}

/// [Speaker] backed by the platform's text-to-speech engine. On iOS this is
/// `AVSpeechSynthesizer`, which runs on the device.
class TtsSpeaker implements Speaker {
  TtsSpeaker() {
    // Play through the silent switch, and mix with other audio.
    _ready = _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
      IosTextToSpeechAudioCategoryOptions.mixWithOthers,
    ]);
  }

  final _tts = FlutterTts();
  late final Future<void> _ready;

  @override
  Future<void> say(String text) async {
    await _ready;
    await _tts.stop();
    await _tts.speak(text);
  }

  @override
  Future<void> dispose() => _tts.stop();
}
