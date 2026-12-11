import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Whether voice commands can work on this phone (D58).
enum VoiceAccess {
  /// Microphone and speech recognition are allowed.
  allowed,

  /// The user did not allow the microphone or speech recognition.
  denied,

  /// The phone cannot recognise speech on the device.
  unsupported,
}

/// Hears what the user says during a run, for voice commands (D58). It
/// only turns sound into words; `matchVoiceCommand` in coach_core decides
/// what they mean. Recognition runs on the phone: nothing heard is saved or
/// sent (NF-4).
abstract interface class VoiceListener {
  /// Asks for microphone and speech recognition access the first time, and
  /// says whether listening can work.
  Future<VoiceAccess> prepare();

  /// Listens until [stop], starting a new listening session whenever one
  /// ends. [onWords] gets the words heard in the current session since it
  /// last forgot ([forget]), each time they change; words from an ended
  /// session are never passed on. [onUnavailable] is called, and listening stops, if the phone turns
  /// out not to recognise speech on the device.
  Future<void> start(
    void Function(String words) onWords, {
    void Function()? onUnavailable,
  });

  /// Ignores the words heard so far in this session, without stopping the
  /// microphone. Called after each command, so it is not acted on twice,
  /// and after the app speaks, so its own voice is not taken as a command.
  /// The microphone keeps running: on iOS, stopping or starting the
  /// recognizer cuts off whatever the app is saying (a rep count heard as
  /// "tw…").
  void forget();

  /// Stops listening (and stops using the microphone) until [start].
  Future<void> stop();
}

/// [VoiceListener] backed by the OS speech recognizer through
/// `speech_to_text`: `SFSpeechRecognizer` on iOS with
/// `requiresOnDeviceRecognition`, so audio never leaves the phone (D58,
/// NF-4). A phone that cannot recognise on the device gets
/// [VoiceAccess.unsupported] and no listening.
class SpeechToTextListener implements VoiceListener {
  SpeechToTextListener();

  final _speech = SpeechToText();

  void Function(String words)? _onWords;
  void Function()? _onUnavailable;
  var _wanted = false;

  /// Counts sessions. Results carry the number of the session they came
  /// from, and only the current one's are passed on: a result already on
  /// its way when [stop] or a failure ends a session must not act.
  var _session = 0;
  var _failures = 0;
  var _unsupported = false;
  Timer? _again;

  /// One listening session at most this long: iOS ends a recognition
  /// request after about a minute.
  static const _sessionLength = Duration(seconds: 50);

  /// A session with no speech for this long ends, and a new one starts.
  /// Long, since each new session starts the microphone again, which cuts
  /// off speech (see [forget]).
  static const _silence = Duration(seconds: 30);

  /// The wait before the next session, and after repeated failures.
  static const _shortWait = Duration(milliseconds: 300);
  static const _longWait = Duration(seconds: 3);

  static const _phrases = [
    "I'm ready",
    "let's go",
    'continue',
    'pause',
    'take a break',
    'add 30 seconds',
    'another minute',
    'more rest',
  ];

  @override
  Future<VoiceAccess> prepare() async {
    if (_unsupported) return VoiceAccess.unsupported;
    final bool ready;
    try {
      ready = await _speech.initialize(
        onError: _onError,
        onStatus: _onStatus,
        // Spoken commands are short; a final result is not waited for.
        finalTimeout: const Duration(milliseconds: 500),
      );
    } on Object {
      return VoiceAccess.unsupported;
    }
    if (ready) return VoiceAccess.allowed;
    final permitted = await _speech.hasPermission;
    return permitted ? VoiceAccess.unsupported : VoiceAccess.denied;
  }

  @override
  Future<void> start(
    void Function(String words) onWords, {
    void Function()? onUnavailable,
  }) async {
    _onWords = onWords;
    _onUnavailable = onUnavailable;
    _wanted = true;
    _failures = 0;
    await _listen();
  }

  /// The words of the current session so far, and those of them to
  /// ignore ([forget]).
  var _latest = '';
  var _ignored = '';

  @override
  void forget() => _ignored = _latest;

  @override
  Future<void> stop() async {
    _wanted = false;
    _session++;
    _again?.cancel();
    _onWords = null;
    _onUnavailable = null;
    await _speech.cancel();
  }

  Future<void> _listen() async {
    if (!_wanted || _unsupported || _speech.isListening) return;
    final session = ++_session;
    _latest = '';
    _ignored = '';
    try {
      await _speech.listen(
        onResult: (result) {
          if (session != _session) return;
          _failures = 0;
          _latest = result.recognizedWords;
          final fresh = wordsAfter(_latest, _ignored);
          if (fresh.isNotEmpty) _onWords?.call(fresh);
        },
        listenOptions: SpeechListenOptions(
          // D58, NF-4: recognise on the phone only, never on a server.
          onDevice: true,
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.confirmation,
          autoPunctuation: false,
          enableHapticFeedback: false,
          listenFor: _sessionLength,
          pauseFor: _silence,
          // Leans recognition towards the commands (iOS contextual
          // strings).
          contextualPhrases: _phrases,
        ),
      );
    } on ListenFailedException catch (e) {
      // No on-device recognition for this language or phone: stop for
      // good rather than fall back to a server.
      if ('${e.message}'.contains('on device')) {
        _unsupported = true;
        _wanted = false;
        _session++;
        // The plugin may still have started the microphone.
        await _speech.cancel();
        final unavailable = _onUnavailable;
        _onWords = null;
        _onUnavailable = null;
        unavailable?.call();
        return;
      }
      _failed();
    } on Object {
      _failed();
    }
  }

  void _onStatus(String status) {
    if (status == SpeechToText.doneStatus ||
        status == SpeechToText.notListeningStatus) {
      _later(_failures > 3 ? _longWait : _shortWait);
    }
  }

  void _onError(SpeechRecognitionError error) => _failed();

  void _failed() {
    _failures++;
    _later(_failures > 3 ? _longWait : _shortWait);
  }

  void _later(Duration wait) {
    if (!_wanted) return;
    _again?.cancel();
    _again = Timer(wait, () => unawaited(_listen()));
  }
}
