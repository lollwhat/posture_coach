import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'voice_providers.dart';

/// What voice commands do, under each voice switch (D58).
const voiceCommandsHint = 'Say "pause", "I\'m ready" or "add 30 seconds".';

/// The voice-command switch on the routine's Ready screen (D58, amended 11
/// Dec), so voice commands that are off can be turned on again without
/// starting a set first. It only stores the choice: iOS asks for the
/// microphone and speech recognition when the run starts listening, as
/// after the pause sheet's switch. Nothing shows where this build has no
/// listener. The exercise screen has [VoiceCommandsButton] instead.
class VoiceCommandsSwitch extends ConsumerWidget {
  const VoiceCommandsSwitch({super.key, this.subtitleStyle});

  final TextStyle? subtitleStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(voiceListenerProvider) == null) {
      return const SizedBox.shrink();
    }
    return SwitchListTile(
      key: const ValueKey('voice_switch'),
      contentPadding: EdgeInsets.zero,
      title: const Text('Voice commands'),
      subtitle: Text(voiceCommandsHint, style: subtitleStyle),
      value: ref.watch(voiceCommandsOnProvider),
      onChanged: (on) =>
          unawaited(ref.read(voiceCommandsProvider.notifier).choose(on)),
    );
  }
}

/// The voice-command toggle in the exercise screen's top bar (D58, amended
/// 11 Dec): the same choice as [VoiceCommandsSwitch], as a round button
/// that takes no room, so the stop note and Start still fit on screen
/// (D30). The icon shows whether they are on; a long press shows the
/// commands. No note pops up: it would cover Start. Nothing shows where
/// this build has no listener.
class VoiceCommandsButton extends ConsumerWidget {
  const VoiceCommandsButton({super.key, this.style});

  final ButtonStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(voiceListenerProvider) == null) {
      return const SizedBox.shrink();
    }
    final on = ref.watch(voiceCommandsOnProvider);
    void toggle() =>
        unawaited(ref.read(voiceCommandsProvider.notifier).choose(!on));

    // One node a screen reader reads as a labelled on/off button.
    return Semantics(
      button: true,
      toggled: on,
      label: 'Voice commands',
      onTap: toggle,
      excludeSemantics: true,
      child: IconButton(
        key: const ValueKey('voice_button'),
        tooltip: 'Voice commands. $voiceCommandsHint',
        icon: Icon(on ? Icons.mic : Icons.mic_off_outlined, size: 22),
        style: style,
        onPressed: toggle,
      ),
    );
  }
}
