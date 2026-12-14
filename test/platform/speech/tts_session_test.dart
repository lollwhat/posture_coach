import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

void main() {
  const channel = MethodChannel('flutter_tts');
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  late List<Object> calls;
  Completer<void>? holdPlayback;

  setUp(() {
    calls = [];
    holdPlayback = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      // flutter_tts checks dart:io Platform.isIOS for setIosAudioCategory,
      // so on a desktop host only the final setup call reaches the channel.
      if (call.method == 'autoStopSharedSession') {
        calls.add(call.arguments as bool);
        if (call.arguments == true) await holdPlayback?.future;
      } else {
        calls.add(call.method);
      }
      return 1;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets('switches playback to shared and back between prompts', (
    tester,
  ) async {
    final speaker = TtsSpeaker()..shareMicrophone(false);
    await speaker.say('1');
    speaker.shareMicrophone(true);
    await speaker.say('2');
    speaker.shareMicrophone(false);
    await speaker.say('3');
    expect(calls, [
      true,
      'stop',
      'speak',
      false,
      'stop',
      'speak',
      true,
      'stop',
      'speak',
    ]);
    await speaker.dispose();
  }, variant: ios);

  testWidgets('initial on waits for playback setup before sharing', (
    tester,
  ) async {
    holdPlayback = Completer<void>();
    final speaker = TtsSpeaker()..shareMicrophone(true);
    final speaking = speaker.say('Start');
    await tester.pump();
    expect(calls, [true]);
    holdPlayback!.complete();
    await speaking;
    expect(calls, [true, false, 'stop', 'speak']);
    await speaker.dispose();
  }, variant: ios);

  testWidgets('rapid changes preserve the last request and skip duplicates', (
    tester,
  ) async {
    final speaker = TtsSpeaker()
      ..shareMicrophone(true)
      ..shareMicrophone(true)
      ..shareMicrophone(false);
    await speaker.say('Start');
    expect(calls, [true, false, true, 'stop', 'speak']);
    await speaker.dispose();
  }, variant: ios);
}
