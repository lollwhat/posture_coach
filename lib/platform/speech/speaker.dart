import 'dart:async';

import 'package:flutter/foundation.dart';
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

/// A [Speaker] that reports when the engine actually starts speaking, for
/// the O2 speech-delay log (NF-2).
abstract interface class SpeechStartReporter {
  /// Called with the text of an utterance when the engine starts playing
  /// it; `null` stops reporting.
  set onSpeechStart(void Function(String text)? callback);
}

/// Whether the app is speaking now (D58). Voice commands ignore what is
/// heard while it is, and forget what was heard after, so the app's own
/// voice ("Start", "Carry on") is never taken as a command.
///
/// It also keeps speech and the microphone apart: when the speech
/// recognizer lets go of the microphone, iOS turns the audio session off
/// and cuts off whatever is playing (a rep count heard as "tw…"). Voice
/// commands report each such stop with [microphoneStopping], and the
/// speaker waits for [microphoneSettled] before it speaks.
class SpeechActivity extends ValueNotifier<bool> {
  SpeechActivity() : super(false);

  var _settled = Future<void>.value();
  var _stopping = 0;

  /// Whether a reported stop of the microphone is still under way.
  bool get microphoneBusy => _stopping > 0;

  /// Completes once every stop reported so far has finished, failed or
  /// not.
  Future<void> get microphoneSettled => _settled;

  /// Reports that the recognizer is letting go of the microphone until
  /// [stopping] completes.
  void microphoneStopping(Future<void> stopping) {
    _stopping++;
    final done = stopping.then<void>((_) {}, onError: (Object _) {});
    unawaited(done.whenComplete(() => _stopping--));
    _settled = Future.wait([_settled, done]).then((_) {});
  }
}

/// [Speaker] backed by the platform's text-to-speech engine. On iOS this is
/// `AVSpeechSynthesizer`, which runs on the device.
///
/// While [shareMicrophone] is on (voice commands, D58), it uses the same
/// iOS audio setup as the speech recognizer, play-and-record through the
/// loudspeaker, so speaking never stops the microphone mid-command.
/// Otherwise it plays only. Both play through the silent switch and mix
/// with other audio. [activity] is told when it speaks.
///
/// `flutter_tts` sends every engine callback to the newest `FlutterTts`, so
/// the app keeps one [TtsSpeaker] for coaching and voice replies alike
/// (`ttsSpeakerProvider`); a second live one would take the first one's
/// end-of-speech reports and so drop its rep counts.
class TtsSpeaker implements Speaker, SpeechStartReporter {
  TtsSpeaker({SpeechActivity? activity})
    // ignore: prefer_initializing_formals, a private field from a named one
    : _activity = activity {
    _ready = _useMicrophoneSetup(false);
    // Only the end of the current utterance clears the flag. Cancels come
    // only from our own stop() in say(), and a late cancel callback for the
    // utterance being replaced must not mark the new one as finished.
    _tts
      ..setStartHandler(() {
        _activity?.value = true;
        if (_currentText case final text?) _onSpeechStart?.call(text);
      })
      ..setCompletionHandler(() {
        _speakingSince = null;
        _activity?.value = false;
      })
      ..setErrorHandler((_) {
        _speakingSince = null;
        _activity?.value = false;
      });
  }

  final SpeechActivity? _activity;

  // Compare against the last request, even while earlier setup is pending.
  var _sharingRequested = false;

  /// Switches the iOS audio setup for voice commands [on] or off.
  void shareMicrophone(bool on) {
    if (_sharingRequested == on) return;
    _sharingRequested = on;
    _ready = _ready.then((_) => _useMicrophoneSetup(on));
  }

  Future<void> _useMicrophoneSetup(bool on) async {
    if (on) {
      await _tts
          .setIosAudioCategory(IosTextToSpeechAudioCategory.playAndRecord, [
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          ]);
    } else {
      await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
        IosTextToSpeechAudioCategoryOptions.mixWithOthers,
      ]);
    }
    // While the recognizer shares the audio session, the end of an
    // utterance must not close it.
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _tts.autoStopSharedSession(!on);
    }
  }

  final _tts = FlutterTts();
  late Future<void> _ready;

  void Function(String text)? _onSpeechStart;

  /// The text last passed to the engine: the one a start report is for,
  /// since say() stops the previous utterance first.
  String? _currentText;

  @override
  set onSpeechStart(void Function(String text)? callback) =>
      _onSpeechStart = callback;

  /// When the current utterance started, or `null` when nothing is
  /// playing. Set before speak() so a call made straight after also sees it.
  DateTime? _speakingSince;

  /// The longest wait for the microphone to settle before speaking, so a
  /// stop that never reports back cannot silence the coaching.
  static const _longestMicrophoneWait = Duration(milliseconds: 500);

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
    if (_activity case final activity? when activity.microphoneBusy) {
      await activity.microphoneSettled.timeout(
        _longestMicrophoneWait,
        onTimeout: () {},
      );
    }
    if (!interrupt && _speaking) return;
    await _tts.stop();
    final started = _speakingSince = DateTime.now();
    _currentText = text;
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
  Future<void> dispose() async {
    await _tts.stop();
    _activity?.value = false;
  }

  /// A [Speaker] for one owner (a set's coaching, the voice replies) that
  /// speaks through this one. Its dispose stops only speech it started, and
  /// clears only the speech-start report it set, so an owner closing late
  /// never cuts off the next one.
  Speaker handle() => _SpeakerHandle(this);

  Object? _lastSpeaker;
  Object? _reportOwner;
}

class _SpeakerHandle implements Speaker, SpeechStartReporter {
  _SpeakerHandle(this._tts);

  final TtsSpeaker _tts;
  var _closed = false;

  @override
  Future<void> say(String text, {bool interrupt = true}) async {
    if (_closed) return;
    _tts._lastSpeaker = this;
    await _tts.say(text, interrupt: interrupt);
  }

  @override
  set onSpeechStart(void Function(String text)? callback) {
    if (callback == null && !identical(_tts._reportOwner, this)) return;
    _tts._reportOwner = callback == null ? null : this;
    _tts.onSpeechStart = callback;
  }

  @override
  Future<void> dispose() async {
    if (_closed) return;
    _closed = true;
    if (identical(_tts._lastSpeaker, this)) await _tts.dispose();
  }
}
