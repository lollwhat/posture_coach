import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/tokens.dart';
import '../../app/widgets/app_dialog.dart';
import '../../platform/speech/speaker.dart';
import '../../platform/speech/voice_listener.dart';
import '../coaching/coaching_providers.dart';
import 'voice_providers.dart';
import 'voice_targets.dart';

/// Voice commands for a routine run (D58), around the run's screens.
///
/// The first run asks once whether to use them (and so the OS asks for the
/// microphone); the answer is kept and changed on the pause sheet, the
/// exercise screen or the routine's Ready screen. While
/// they are on, the run is showing ([active]) and the app is in front, it
/// listens and acts on what [matchVoiceCommand] finds:
/// * "pause": [onPause], unless already paused;
/// * "I'm ready": [onResume] while paused, otherwise starts what the
///   newest [VoiceTarget] is waiting for;
/// * "add 30 seconds": lengthens the countdown showing, if any.
///
/// What is heard while the app is speaking, and just after, is ignored and
/// then forgotten (`wordsAfter`), so the app's own voice is not taken as a
/// command. The microphone keeps running meanwhile: on iOS, stopping it
/// cuts off whatever the app is saying. Each command
/// shows briefly at the top of the screen; pausing and added rest are also
/// said aloud, in words that are not commands.
class VoiceCommandHost extends ConsumerStatefulWidget {
  const VoiceCommandHost({
    super.key,
    required this.active,
    required this.isPaused,
    required this.onPause,
    required this.onResume,
    required this.child,
  });

  final bool active;
  final ValueGetter<bool> isPaused;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final Widget child;

  /// After a command, the same words are not acted on again for this long.
  static const repeatGap = Duration(milliseconds: 1500);

  /// After the app stops speaking, this long before listening again, so
  /// the end of its voice is not heard.
  static const echoGap = Duration(milliseconds: 400);

  /// How long a heard command shows.
  static const shownFor = Duration(seconds: 2);

  @override
  ConsumerState<VoiceCommandHost> createState() => _VoiceCommandHostState();
}

class _VoiceCommandHostState extends ConsumerState<VoiceCommandHost>
    with WidgetsBindingObserver {
  final _targets = VoiceTargets();
  late final VoiceListener? _listener = ref.read(voiceListenerProvider);
  late final SpeechActivity _activity = ref.read(speechActivityProvider);
  Speaker? _speaker;

  var _listening = false;
  var _inFront = true;
  var _asking = false;

  /// Runs for [VoiceCommandHost.repeatGap] after a command.
  Timer? _recent;
  Timer? _afterSpeech;
  Timer? _hideHeard;
  String? _heard;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _activity.addListener(_speakingChanged);
    if (_listener != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _askOnce());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activity.removeListener(_speakingChanged);
    _afterSpeech?.cancel();
    _hideHeard?.cancel();
    _recent?.cancel();
    if (_listening) _letGo(_listener?.stop());
    unawaited(_speaker?.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inFront = state == AppLifecycleState.resumed;
    if (inFront == _inFront) return;
    // Not on `inactive` alone: Control Center and permission prompts make
    // the app inactive without leaving it.
    if (state == AppLifecycleState.inactive) return;
    _inFront = inFront;
    _sync();
  }

  @override
  void didUpdateWidget(VoiceCommandHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _sync();
  }

  /// The first run asks once (D58). Only a tap on one of its buttons is
  /// an answer: a dialog dismissed another way stores nothing, and the next
  /// run asks again.
  Future<void> _askOnce() async {
    final choice = await ref.read(voiceCommandsProvider.future);
    if (choice != null || !mounted || !widget.active) return;
    _asking = true;
    final yes = await askAppDialog(
      context,
      title: 'Use voice commands?',
      message:
          'Say "I\'m ready" to start, "pause" to pause and "add 30 '
          'seconds" for more rest, so you can stay in place. Your phone '
          'turns speech into words itself: nothing you say is saved or '
          'sent. You can change this before you start or on the pause '
          'sheet.',
      confirmLabel: 'Use voice',
      cancelLabel: 'Not now',
      primaryConfirm: true,
    );
    _asking = false;
    if (!mounted) return;
    if (yes == null) {
      // Dismissed, not answered: the [_wanted] check must see the end of
      // the question.
      _sync();
      return;
    }
    await turn(yes, justChosen: true);
  }

  /// Turns voice commands [on] or off, asking the OS for access when
  /// turning on. Access refused leaves them off, stored, with a note. A
  /// phone that cannot start recognising leaves them off until the app
  /// restarts, keeping a yes [justChosen] in the first-run question
  /// ([VoiceCommandsController.startFailed]).
  Future<void> turn(bool on, {bool justChosen = false}) async {
    final listener = _listener;
    if (listener == null) return;
    if (on) {
      final access = await listener.prepare();
      if (!mounted) return;
      if (access == VoiceAccess.denied) {
        await ref.read(voiceCommandsProvider.notifier).choose(false);
        if (!mounted) return;
        _show(
          'Voice commands need the microphone and speech recognition. '
          'You can allow them in Settings.',
          duration: const Duration(seconds: 5),
        );
        return;
      }
      if (access == VoiceAccess.unsupported) {
        _unavailable(justChosen: justChosen);
        return;
      }
    }
    await ref.read(voiceCommandsProvider.notifier).choose(on);
  }

  /// The phone could not start recognising speech on the device: off,
  /// with a note saying whether the next app start tries again
  /// ([VoiceCommandsController.startFailed]).
  void _unavailable({bool justChosen = false}) {
    if (!mounted) return;
    _listening = false;
    unawaited(_noteUnavailable(justChosen));
  }

  Future<void> _noteUnavailable(bool justChosen) async {
    final kept = await ref
        .read(voiceCommandsProvider.notifier)
        .startFailed(justChosen: justChosen);
    if (!mounted) return;
    _show(
      kept ? _unavailableNowNote : _unsupportedNote,
      duration: const Duration(seconds: 5),
    );
  }

  bool get _wanted =>
      !_asking &&
      _inFront &&
      widget.active &&
      ref.read(voiceCommandsOnProvider);

  void _sync() {
    final listener = _listener;
    if (listener == null) return;
    if (_wanted && !_listening) {
      _listening = true;
      unawaited(_start(listener));
    } else if (!_wanted && _listening) {
      _listening = false;
      _letGo(listener.stop());
    }
  }

  Future<void> _start(VoiceListener listener) async {
    // Access is asked for again only if it was never given; a phone that
    // lost it turns voice off.
    final access = await listener.prepare();
    if (!mounted || !_listening) return;
    if (access == VoiceAccess.unsupported) {
      _unavailable();
      return;
    }
    if (access != VoiceAccess.allowed) {
      _listening = false;
      await turn(true);
      return;
    }
    await listener.start(_heardWords, onUnavailable: _unavailable);
  }

  static const _unavailableNowNote =
      'This phone cannot recognise speech by itself right now, so voice '
      'commands are off until you close the app and open it again.';

  static const _unsupportedNote =
      'This phone cannot recognise speech by itself, so voice commands are '
      'off.';

  /// Tells the speaker the microphone is being let go, so nothing is said
  /// until it is: iOS would cut it off.
  void _letGo(Future<void>? stopping) {
    if (stopping == null) return;
    _activity.microphoneStopping(stopping);
  }

  void _speakingChanged() {
    if (!_listening) return;
    _afterSpeech?.cancel();
    if (_activity.value) return;
    _afterSpeech = Timer(VoiceCommandHost.echoGap, () {
      if (_listening) _listener?.forget();
    });
  }

  void _heardWords(String words) {
    if (!mounted || !_listening || _activity.value) return;
    if (_afterSpeech?.isActive ?? false) return;
    final command = matchVoiceCommand(words);
    if (command == null) return;
    if (_recent?.isActive ?? false) return;
    _recent = Timer(VoiceCommandHost.repeatGap, () {});
    _listener?.forget();
    _act(command);
  }

  void _act(VoiceCommand command) {
    final paused = widget.isPaused();
    // A dialog over the run (End routine?) is answered by tap: only pause
    // acts behind it, never what would start or lengthen something.
    final inFront = ModalRoute.of(context)?.isCurrent ?? true;
    if (!inFront && command is! PauseCommand) return;
    switch (command) {
      case PauseCommand():
        if (paused) return;
        widget.onPause();
        _show('Paused. Say "I\'m ready" to carry on.');
        _say('Paused.');
      case ReadyCommand() when paused:
        final readyToo = _targets.current?.readyAfterResume ?? false;
        widget.onResume();
        _show('Carrying on');
        if (readyToo) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !widget.isPaused()) _targets.ready();
          });
        }
      case ReadyCommand():
        if (_targets.ready()) _show('Starting');
      case AddRestCommand(:final seconds):
        if (paused) return;
        switch (_targets.addRest(seconds)) {
          case null:
            return;
          case 0:
            _show('The rest is already as long as it can be');
          case final added:
            _show('Added $added s of rest');
            _say(
              'Rest extended by $added ${added == 1 ? 'second' : 'seconds'}.',
            );
        }
    }
  }

  void _say(String text) {
    final speaker = _speaker ??= ref.read(speakerFactoryProvider)();
    unawaited(speaker.say(text));
  }

  void _show(String text, {Duration duration = VoiceCommandHost.shownFor}) {
    _hideHeard?.cancel();
    setState(() => _heard = text);
    _hideHeard = Timer(duration, () {
      if (mounted) setState(() => _heard = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Listening follows the choice as it changes (the pause sheet's
    // switch, the first-run question).
    ref.listen(voiceCommandsOnProvider, (_, _) => _sync());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
    final heard = _heard;
    return VoiceScope(
      targets: _targets,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (heard != null)
            Positioned(
              left: Spacing.screen,
              right: Spacing.screen,
              top: MediaQuery.paddingOf(context).top + Spacing.s,
              child: IgnorePointer(child: _HeardChip(text: heard)),
            ),
        ],
      ),
    );
  }
}

/// What a voice command did, shown for a moment at the top (D58). A live
/// region, so screen readers say it too.
class _HeardChip extends StatelessWidget {
  const _HeardChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          key: const Key('voice-heard'),
          decoration: BoxDecoration(
            color: scheme.inverseSurface,
            borderRadius: BorderRadius.circular(Spacing.l),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.m,
              vertical: Spacing.s,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.mic, size: 18, color: scheme.onInverseSurface),
                const SizedBox(width: Spacing.s),
                Flexible(
                  child: Text(
                    text,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onInverseSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
