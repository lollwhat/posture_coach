import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

void main() {
  group('SpeechActivity microphone gate (D58)', () {
    test('settled at once when nothing was reported', () async {
      final activity = SpeechActivity();
      expect(activity.microphoneBusy, isFalse);
      await activity.microphoneSettled;
    });

    test('busy until every reported stop has finished', () async {
      final activity = SpeechActivity();
      final first = Completer<void>();
      final second = Completer<void>();
      activity
        ..microphoneStopping(first.future)
        ..microphoneStopping(second.future);
      var settled = false;
      unawaited(activity.microphoneSettled.then((_) => settled = true));

      first.complete();
      await pumpEventQueue();
      expect(activity.microphoneBusy, isTrue);
      expect(settled, isFalse);

      second.complete();
      await pumpEventQueue();
      expect(activity.microphoneBusy, isFalse);
      expect(settled, isTrue);
    });

    test('a stop that fails still settles', () async {
      final activity = SpeechActivity();
      final stopping = Completer<void>();
      activity.microphoneStopping(stopping.future);
      stopping.completeError(StateError('plugin failed'));
      await activity.microphoneSettled;
      expect(activity.microphoneBusy, isFalse);
    });
  });
}
