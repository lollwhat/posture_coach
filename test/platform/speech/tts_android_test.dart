import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

void main() {
  testWidgets(
    'Android speaks without Apple audio session methods',
    (tester) async {
      const channel = MethodChannel('flutter_tts');
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'stop' || call.method == 'speak') return 1;
        // Android returns notImplemented for autoStopSharedSession.
        throw MissingPluginException(call.method);
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final speaker = TtsSpeaker()..shareMicrophone(false);
      await speaker.say('Start');
      expect(calls, ['stop', 'speak']);
      await speaker.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
