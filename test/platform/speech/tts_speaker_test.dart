/// The speaker waits for the microphone to be let go before it speaks
/// (D58): on iOS, letting go of the microphone cuts off whatever is
/// playing. The engine is a fake `flutter_tts` channel.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_tts');
  late List<String> spoken;

  setUp(() {
    spoken = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'speak') spoken.add(call.arguments as String);
          return 1;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('speaks at once when the microphone is not being let go', (
    tester,
  ) async {
    final speaker = TtsSpeaker(activity: SpeechActivity());
    await speaker.say('1');
    expect(spoken, ['1']);
  });

  testWidgets('waits until the microphone has been let go', (tester) async {
    final activity = SpeechActivity();
    final speaker = TtsSpeaker(activity: activity);
    final letGo = Completer<void>();
    activity.microphoneStopping(letGo.future);
    unawaited(speaker.say('2'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(spoken, isEmpty);
    letGo.complete();
    await tester.pump();
    expect(spoken, ['2']);
  });

  testWidgets('speaks anyway when letting go never finishes, so no count is '
      'lost', (tester) async {
    final activity = SpeechActivity();
    final speaker = TtsSpeaker(activity: activity);
    activity.microphoneStopping(Completer<void>().future);
    unawaited(speaker.say('3'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(spoken, isEmpty);
    await tester.pump(const Duration(milliseconds: 150));
    expect(spoken, ['3']);
  });
}
