import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppLifecycleState;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/coaching_controller.dart';
import 'package:posture_coach/platform/speech/speaker.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const heart = MethodChannel('formly/heart');
  const tts = MethodChannel('flutter_tts');
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  late SpeechActivity activity;
  late TtsSpeaker speaker;
  late List<String> fallback;
  late List<String> started;
  late List<MethodCall> calls;
  late List<bool> autoStop;
  late Future<Object?> Function(MethodCall) play;

  Future<void> event(String name, int id) => messenger.handlePlatformMessage(
    heart.name,
    heart.codec.encodeMethodCall(MethodCall(name, id)),
    null,
  );
  List<MethodCall> plays() => calls.where((c) => c.method == 'play').toList();

  setUp(() {
    calls = [];
    started = [];
    fallback = [];
    autoStop = [];
    play = (_) async => true;
    messenger.setMockMethodCallHandler(tts, (call) async {
      if (call.method == 'speak') fallback.add(call.arguments as String);
      if (call.method == 'autoStopSharedSession') {
        autoStop.add(call.arguments as bool);
      }
      return 1;
    });
    messenger.setMockMethodCallHandler(heart, (call) async {
      calls.add(call);
      if (call.method == 'play') return play(call);
      return null;
    });
  });

  void open({bool enabled = true}) {
    activity = SpeechActivity();
    speaker = TtsSpeaker(activity: activity, heart: enabled)
      ..onSpeechStart = started.add;
    addTearDown(speaker.close);
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(tts, null);
    messenger.setMockMethodCallHandler(heart, null);
  });

  testWidgets('production provider honors the build flag on iOS', (
    tester,
  ) async {
    final scope = ProviderContainer();
    addTearDown(scope.dispose);
    final handle = scope.read(speakerFactoryProvider)();
    await handle.say('Start');
    const enabled = bool.fromEnvironment('HEART_VOICE');
    expect(plays(), hasLength(enabled ? 1 : 0));
    expect(fallback, enabled ? isEmpty : ['Start']);
    await handle.dispose();
  }, variant: ios);

  testWidgets('background cancels the composite and never replays on return', (
    tester,
  ) async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    open();
    await speaker.say('8. Done. Rest for 30 seconds.');
    await event('started', 1);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    await speaker.say('Start');
    await event('failed', 1);
    expect(calls.map((c) => c.method), ['play', 'stop']);
    expect(activity.value, isFalse);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(plays(), hasLength(1));
    expect(fallback, isEmpty);
    await speaker.say('Carry on');
    expect(plays(), hasLength(2));
  }, variant: ios);

  testWidgets('an old start is not credited to a new timing owner', (
    tester,
  ) async {
    open();
    final first = speaker.handle();
    final second = speaker.handle();
    (first as SpeechStartReporter).onSpeechStart = started.add;
    await first.say('1');
    (second as SpeechStartReporter).onSpeechStart = started.add;
    await event('started', 1);
    expect(started, isEmpty);
    await second.say('2');
    await first.dispose();
    await event('started', 2);
    expect(started, ['2']);
    await second.dispose();
  }, variant: ios);

  testWidgets('disabled uses system TTS without native playback', (
    tester,
  ) async {
    open(enabled: false);
    await speaker.say('Start');
    expect(fallback, ['Start']);
    expect(calls, isEmpty);
  }, variant: ios);

  testWidgets(
    'Android ignores opt-in and Apple session options',
    (tester) async {
      open();
      await speaker.say('Start');
      expect(fallback, ['Start']);
      expect(calls, isEmpty);
      expect(autoStop, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('one composite, one clock start, no counts over a cue', (
    tester,
  ) async {
    open();
    speaker.shareMicrophone(true);
    final gate = Completer<void>();
    activity.microphoneStopping(gate.future);
    const text = "That's it. 8. Done. Rest for 30 seconds.";
    final pending = speaker.say(text);
    await tester.pump(const Duration(milliseconds: 100));
    expect(plays(), isEmpty);
    gate.complete();
    await pending;
    expect(autoStop, [true, false]);
    expect(plays().single.arguments, {
      'id': 1,
      'keys': ["That's it", '8', 'Done', 'Rest for 30 seconds'],
    });
    expect(started, isEmpty);
    expect(activity.value, isTrue);
    await event('started', 1);
    await event('started', 1);
    expect(started, [text]);
    final other = speaker.handle();
    await other.say('9', interrupt: false);
    await other.dispose();
    expect(calls, hasLength(1));
    await event('finished', 1);
    expect(activity.value, isFalse);
    await speaker.say('10', interrupt: false);
    expect(plays(), hasLength(2));
    expect(fallback, isEmpty);
  }, variant: ios);

  testWidgets('late callbacks and owner disposal never stop a replacement', (
    tester,
  ) async {
    open();
    final old = speaker.handle();
    final next = speaker.handle();
    await old.say('1');
    await next.say('Keep your elbows level.');
    await old.dispose();
    for (final name in ['started', 'failed', 'finished', 'cancelled']) {
      await event(name, 1);
    }
    expect(calls.map((c) => c.method), ['play', 'play']);
    expect(activity.value, isTrue);
    await event('started', 2);
    await event('cancelled', 2);
    expect(started, ['Keep your elbows level.']);
    expect(activity.value, isFalse);
    expect(fallback, isEmpty);
    await next.dispose();
    expect(calls.last.method, 'stop');
  }, variant: ios);

  testWidgets(
    'pause cancels pending reminder, owner resumes and yields to voice reply',
    (tester) async {
      open();
      final set = speaker.handle();
      final control = set as StoppableSpeaker;
      final reply = speaker.handle();
      final gate = Completer<void>();
      activity.microphoneStopping(gate.future);
      final pending = set.say('Five seconds left.', interrupt: false);
      await tester.pump();
      await control.stop();
      gate.complete();
      await pending;
      expect(plays(), isEmpty);
      await set.say('10. Done. ${otherSidePrompt()}');
      expect(activity.value, isTrue);
      await control.stop();
      expect(activity.value, isFalse);
      await set.say(workoutComplete, interrupt: false);
      await reply.say('Rest extended by 15 seconds.');
      await set.say('Five seconds left.', interrupt: false);
      await control.stop();
      await set.dispose();
      expect(plays(), hasLength(3));
      expect(calls.last.method, 'play');
      expect(activity.value, isTrue);
      await reply.dispose();
      expect(activity.value, isFalse);
      expect(fallback, isEmpty);
    },
    variant: ios,
  );

  testWidgets(
    'missing completion clip falls back once with correction and count',
    (tester) async {
      open();
      play = (_) async => false;
      const line = 'Elbows level. 10. $workoutComplete';
      await speaker.say(line);
      await speaker.say('Five seconds left.', interrupt: false);
      expect(fallback, [line]);
      expect(plays(), hasLength(1));
      await speaker.dispose();
    },
    variant: ios,
  );

  testWidgets('closing during microphone shutdown prevents late playback', (
    tester,
  ) async {
    open();
    final gate = Completer<void>();
    activity.microphoneStopping(gate.future);
    final owner = speaker.handle();
    final pending = owner.say('Paused.');
    await tester.pump();
    await owner.dispose();
    gate.complete();
    await pending;
    expect(plays(), isEmpty);
    expect(fallback, isEmpty);
  }, variant: ios);

  testWidgets(
    'missing segment, channel or playback failure uses the full text once',
    (tester) async {
      open();
      const text = 'Elbows level. 7. Done. Rest for 45 seconds.';
      play = (_) async => false;
      await speaker.say(text);
      play = (_) async => throw MissingPluginException();
      await speaker.say(text);
      play = (_) async => throw PlatformException(code: 'audio');
      await speaker.say(text);
      play = (_) async => true;
      await speaker.say(text);
      await event('failed', 4);
      await event('failed', 4);
      expect(fallback, List.filled(4, text));
      expect(started, isEmpty);
      for (final name in ['speak.onStart', 'speak.onComplete']) {
        await messenger.handlePlatformMessage(
          tts.name,
          tts.codec.encodeMethodCall(MethodCall(name)),
          null,
        );
      }
      expect(started, [text]);
      expect(activity.value, isFalse);
    },
    variant: ios,
  );

  testWidgets('a failure after start never repeats a count or instruction', (
    tester,
  ) async {
    open();
    await speaker.say('7. Done. Rest for 45 seconds.');
    await event('started', 1);
    await event('failed', 1);
    expect(fallback, isEmpty);
    expect(activity.value, isFalse);
    await speaker.say('8', interrupt: false);
    expect(plays(), hasLength(2));
  }, variant: ios);

  testWidgets('lost fallback completion eventually releases a long handoff', (
    tester,
  ) async {
    open();
    play = (_) async => false;
    final text = 'If comfortable, go lower. 8. Done. ${otherSidePrompt()}';
    await speaker.say(text);
    await messenger.handlePlatformMessage(
      tts.name,
      tts.codec.encodeMethodCall(const MethodCall('speak.onStart')),
      null,
    );
    await tester.pump(const Duration(seconds: 11));
    expect(activity.value, isTrue);
    await speaker.say('9', interrupt: false);
    expect(fallback, [text]);
    await tester.pump(const Duration(seconds: 6));
    expect(activity.value, isFalse);
    play = (_) async => true;
    await speaker.say('10', interrupt: false);
    expect(plays(), hasLength(2));
  }, variant: ios);

  testWidgets(
    'a stale fallback timeout cannot clear a replacement or outlive disposal',
    (tester) async {
      open();
      play = (_) async => false;
      final old = speaker.handle();
      await old.say('Start');
      await tester.pump(const Duration(seconds: 10));
      final next = speaker.handle();
      await next.say('Carry on');
      await old.dispose();
      await tester.pump(const Duration(seconds: 7));
      expect(activity.value, isTrue);
      await next.dispose();
      expect(activity.value, isFalse);
      // The fake clock also checks for pending timers at test end.
    },
    variant: ios,
  );

  testWidgets('a slow miss cannot restart speech after an interruption', (
    tester,
  ) async {
    open();
    final pending = Completer<bool>();
    play = (_) => pending.future;
    final first = speaker.say('Carry on');
    await tester.pump();
    expect(plays(), hasLength(1));
    play = (_) async => true;
    await speaker.say('Paused.');
    pending.complete(false);
    await first;
    await event('started', 2);
    expect(started, ['Paused.']);
    expect(fallback, isEmpty);
  }, variant: ios);

  testWidgets(
    'catalogue cues and app framing, handoff and duration phrases resolve',
    (tester) async {
      open();
      Map<String, dynamic> load(String file) =>
          jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
      final keys = load('tool/heart/phrases.json').keys.toSet();
      expect(keys, hasLength(37));
      keys.addAll([
        for (var n = 1; n <= 30; n++) '$n',
        for (var n = 1; n <= 180; n++)
          "Rest extended by $n ${n == 1 ? 'second' : 'seconds'}",
        for (var n = 15; n <= 180; n += 15) 'Rest for $n seconds',
      ]);
      final cues = <String>{};
      for (final exercise in ['wall_slide', 'split_squat']) {
        final data = load('assets/exercises/$exercise.json');
        final rule = data['rules'].first;
        for (final field in ['cue', 'repeatCue', 'confirmCue']) {
          cues.add(data['cues'][rule[field]] as String);
        }
      }
      expect(cues, hasLength(5));
      for (final line in [
        ...cues,
        'Next up, wall slides. Face the phone.',
        'Next up, split squats. Turn so your left side faces the phone.',
        'Five seconds left.',
        'Check your summary.',
        'Keep your elbows level. 10. Workout complete. Nicely done.',
        'Start',
        'Carry on',
        'Get into position. I will start when I can see you.',
        'Keep your arms in view.',
        'Keep your knees and feet in view.',
        for (final problem in FramingProblem.values.skip(1))
          for (final side in [...Side.values, null])
            'Paused. ${framingPrompt(problem, side)}',
        for (final side in Side.values) switchSidePrompt(side, turn: true),
        otherSidePrompt(),
        otherSidePrompt(isHold: true),
        for (var n = 1; n <= 30; n++) '$n',
        for (var n = 15; n <= 180; n += 15) '8. Done. Rest for $n seconds.',
        '4. Halfway.',
        '28. Two to go.',
        for (final cue in cues) '$cue 30. Done. ${otherSidePrompt()}',
        for (var n = 1; n <= 180; n++)
          "Rest extended by $n ${n == 1 ? 'second' : 'seconds'}.",
      ]) {
        await speaker.say(line);
        final segments = plays().last.arguments['keys'] as List;
        for (final key in segments) {
          expect(keys, contains(key), reason: line);
        }
      }
    },
    variant: ios,
  );
}
