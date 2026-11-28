import 'package:flutter_tts/flutter_tts.dart';

/// Speaks short prompts aloud, so a person away from the screen knows what
/// is happening.
abstract interface class Speaker {
  /// Speaks [text]. By default anything still playing is cut off first.
  /// With [interrupt] false, [text] is dropped instead if something is
  /// still being spoken, so a rep count never cuts off a correction (D34).
  Future<void> say(String text, {bool interrupt = true});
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
    // Only the end of the current utterance clears the flag. Cancels come
    // only from our own stop() in say(), and a late cancel callback for the
    // utterance being replaced must not mark the new one as finished.
    _tts
      ..setCompletionHandler(() => _speakingSince = null)
      ..setErrorHandler((_) => _speakingSince = null);
  }

  final _tts = FlutterTts();
  late final Future<void> _ready;

  /// When the current utterance started, or `null` when nothing is
  /// playing. Set before speak() so a call made straight after also sees it.
  DateTime? _speakingSince;

  /// Longer than any cue takes to say. If the engine never reports the end
  /// of an utterance, the flag is treated as stale after this, so counts
  /// are never dropped for the rest of a set.
  static const _longestUtterance = Duration(seconds: 10);

  bool get _speaking {
    final since = _speakingSince;
    return since != null &&
        DateTime.now().difference(since) < _longestUtterance;
  }

  @override
  Future<void> say(String text, {bool interrupt = true}) async {
    await _ready;
    if (!interrupt && _speaking) return;
    await _tts.stop();
    final started = _speakingSince = DateTime.now();
    try {
      // 1 means the engine accepted the utterance (Android); iOS returns 1
      // too. Anything else means nothing will play.
      final result = await _tts.speak(text);
      if (result != 1 && identical(_speakingSince, started)) {
        _speakingSince = null;
      }
    } on Object {
      if (identical(_speakingSince, started)) _speakingSince = null;
      rethrow;
    }
  }

  @override
  Future<void> dispose() => _tts.stop();
}
