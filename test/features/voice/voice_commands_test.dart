/// Voice commands in a run (D58): the first-run question, listening only
/// while a run shows, and what "I'm ready", "pause" and "add 30 seconds"
/// do on each screen. The speech recognizer is a fake: what the phone
/// actually hears is checked on the iPhone, not here.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/widgets/app_dialog.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/features/routines/run_change_over.dart';
import 'package:posture_coach/features/voice/voice_host.dart';
import 'package:posture_coach/features/voice/voice_providers.dart';
import 'package:posture_coach/platform/speech/voice_listener.dart';

import '../../support/accessibility.dart';
import '../../support/coaching_run_driver.dart';
import '../../support/fake_voice_listener.dart';
import '../../support/test_content.dart';

Finder _key(String key) => find.byKey(Key(key));

void main() {
  late FakeVoiceListener voice;
  late CoachingRunDriver run;
  late InMemorySettingsRepository settings;

  setUp(() => voice = FakeVoiceListener());

  /// A routine run with voice commands [on] (`null`: not asked yet).
  Future<void> open(
    WidgetTester tester,
    List<String> ids, {
    bool? on = true,
    int sets = 1,
  }) async {
    settings = InMemorySettingsRepository(completedOnboarding);
    if (on != null) await settings.saveVoiceCommands(on);
    run = CoachingRunDriver(tester);
    await run.openRoutine(
      ids,
      sets: sets,
      settings: settings,
      overrides: [voiceListenerProvider.overrideWithValue(voice)],
    );
  }

  /// The user says [words]; lets the app act, then lets the repeat gap
  /// pass so the next command counts.
  Future<void> say(WidgetTester tester, String words) async {
    voice.hear(words);
    await tester.pump();
    await run.settleLoad();
    await tester.pump(VoiceCommandHost.repeatGap);
  }

  group('the first run asks once', () {
    testWidgets('Not now keeps voice off: no microphone', (tester) async {
      await open(tester, ['wall_slide'], on: null);
      expect(find.text('Use voice commands?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AppDialog),
          matching: find.text('Not now'),
        ),
      );
      await tester.pumpAndSettle();
      expect(voice.prepared, 0);
      expect(voice.listening, isFalse);
      expect(run.container.read(voiceCommandsProvider).value, isFalse);
    });

    testWidgets('Use voice asks the phone for access and listens', (
      tester,
    ) async {
      await open(tester, ['wall_slide'], on: null);
      await tester.tap(find.text('Use voice'));
      await tester.pumpAndSettle();
      expect(voice.prepared, greaterThan(0));
      expect(voice.listening, isTrue);
      expect(run.container.read(voiceCommandsProvider).value, isTrue);
    });

    testWidgets('access refused leaves voice off, with a note', (tester) async {
      voice.access = VoiceAccess.denied;
      await open(tester, ['wall_slide'], on: null);
      await tester.tap(find.text('Use voice'));
      await tester.pump();
      await tester.pump();
      expect(voice.listening, isFalse);
      expect(run.container.read(voiceCommandsProvider).value, isFalse);
      expect(find.textContaining('You can allow them in Settings'), findsOne);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('dismissed without an answer, nothing is stored: the '
        'question stays unanswered for the next run', (tester) async {
      await open(tester, ['wall_slide'], on: null);
      expect(find.text('Use voice commands?'), findsOneWidget);
      // A tap on the scrim, outside the dialog.
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.text('Use voice commands?'), findsNothing);
      expect(voice.prepared, 0);
      expect(voice.listening, isFalse);
      expect(await settings.loadVoiceCommands(), isNull);
      expect(run.container.read(voiceCommandsProvider).value, isNull);
    });

    testWidgets('a yes whose first start fails stays stored: off only '
        'until the app is next opened', (tester) async {
      await open(tester, ['wall_slide'], on: null);
      await tester.tap(find.text('Use voice'));
      await tester.pumpAndSettle();
      expect(voice.listening, isTrue);
      voice.unavailable();
      await tester.pump();
      await tester.pump();
      expect(voice.listening, isFalse);
      expect(run.container.read(voiceCommandsProvider).value, isFalse);
      expect(await settings.loadVoiceCommands(), isTrue);
      expect(
        find.textContaining('until you close the app and open it again'),
        findsOne,
      );
      // It does not try again in this app session.
      final prepared = voice.prepared;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 5));
      expect(voice.prepared, prepared);
      expect(voice.listening, isFalse);
    });

    testWidgets('a yes on a phone that cannot start recognising stays '
        'stored, with a note', (tester) async {
      voice.access = VoiceAccess.unsupported;
      await open(tester, ['wall_slide'], on: null);
      await tester.tap(find.text('Use voice'));
      await tester.pump();
      await tester.pump();
      expect(voice.listening, isFalse);
      expect(run.container.read(voiceCommandsProvider).value, isFalse);
      expect(await settings.loadVoiceCommands(), isTrue);
      expect(find.textContaining('cannot recognise speech'), findsOne);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('answered once, it is not asked again', (tester) async {
      await open(tester, ['wall_slide']);
      expect(find.text('Use voice commands?'), findsNothing);
      expect(voice.listening, isTrue);
    });

    testWidgets('a build without a listener never asks', (tester) async {
      run = CoachingRunDriver(tester);
      await run.openRoutine(['wall_slide']);
      expect(find.text('Use voice commands?'), findsNothing);
      expect(_key('pause-voice'), findsNothing);
    });
  });

  testWidgets('"I\'m ready" on the change-over starts coaching with no setup '
      'step: the phone is propped', (tester) async {
    await open(tester, ['wall_slide']);
    expect(find.byType(ChangeOverView), findsOneWidget);
    expect(
      find.text('Back against the wall, facing the phone'),
      findsOneWidget,
    );
    await say(tester, "OK I'm ready");
    expect(find.text('Set up'), findsNothing);
    expect(run.sources, hasLength(1));
    expect(run.source.running, isTrue);
    expect(voice.forgets, greaterThan(0));
  });

  testWidgets('"I\'m ready" on the setup step starts counting', (tester) async {
    await open(tester, ['wall_slide']);
    await run.startStep();
    expect(find.text('Set up'), findsOneWidget);
    await say(tester, 'ready');
    expect(find.text('Set up'), findsNothing);
    expect(run.source.running, isTrue);
  });

  testWidgets('"pause" mid-set pauses the run; "I\'m ready" carries on '
      'counting with no tap', (tester) async {
    await open(tester, ['wall_slide']);
    await say(tester, "let's go");
    expect(run.source.running, isTrue);

    await say(tester, 'pause for a bit');
    expect(_key('pause-sheet'), findsOneWidget);
    expect(run.source.running, isFalse);
    expect(run.speaker.said, contains('Paused.'));
    // Still listening while paused, so it can be resumed by voice.
    expect(voice.listening, isTrue);

    await say(tester, 'I can continue');
    expect(_key('pause-sheet'), findsNothing);
    expect(find.text('Set up'), findsNothing);
    expect(run.sources.last.running, isTrue);
  });

  testWidgets('"add 30 seconds" lengthens the rest on the summary; '
      '"I\'m ready" starts the next set', (tester) async {
    await open(tester, ['wall_slide'], sets: 2);
    await say(tester, 'ready');
    await run.play();
    expect(find.text('Set 2 of 2 starts in 0:30'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    voice.hear('add thirty more seconds');
    await tester.pump();
    expect(find.text('Set 2 of 2 starts in 0:50'), findsOneWidget);
    await tester.pump(VoiceCommandHost.repeatGap);
    expect(run.speaker.said, contains('Rest extended by 30 seconds.'));

    await say(tester, "I'm ready");
    expect(_key('summary-rest'), findsNothing);
    expect(run.sources, hasLength(2));
    expect(run.source.running, isTrue);
  });

  testWidgets('a paused run takes no "add" or "ready" for the rest, only '
      'resume', (tester) async {
    await open(tester, ['wall_slide'], sets: 2);
    await say(tester, 'ready');
    await run.play();
    await say(tester, 'take a break');
    expect(_key('pause-sheet'), findsOneWidget);
    await say(tester, 'add a minute');
    expect(find.text('Set 2 of 2 starts in 0:30'), findsOneWidget);
    await say(tester, 'ready');
    expect(_key('pause-sheet'), findsNothing);
    // Resumed only: the rest goes on.
    expect(_key('summary-rest'), findsOneWidget);
  });

  testWidgets('words heard while the app speaks are not commands', (
    tester,
  ) async {
    await open(tester, ['wall_slide']);
    final activity = run.container.read(speechActivityProvider);
    activity.value = true;
    await say(tester, 'ready');
    expect(find.byType(ChangeOverView), findsOneWidget);
    activity.value = false;
    // Just after it speaks, the end of its voice is not heard either.
    voice.hear('ready');
    await tester.pump();
    expect(find.byType(ChangeOverView), findsOneWidget);
    await tester.pump(VoiceCommandHost.echoGap);
    await say(tester, 'ready');
    expect(find.byType(ChangeOverView), findsNothing);
  });

  testWidgets('a command and the app speaking only make the listener forget '
      'what it heard: the microphone keeps running', (tester) async {
    // On iOS, stopping or starting the recognizer cuts off speech.
    await open(tester, ['wall_slide']);
    final activity = run.container.read(speechActivityProvider);
    await say(tester, 'pause');
    expect(voice.forgets, 1);
    expect(voice.listening, isTrue);
    activity
      ..value = true
      ..value = false;
    await tester.pump(VoiceCommandHost.echoGap);
    expect(voice.forgets, 2);
    expect(voice.listening, isTrue);
    expect(activity.microphoneBusy, isFalse);
  });

  testWidgets('nothing is said while the microphone is being let go', (
    tester,
  ) async {
    await open(tester, ['wall_slide']);
    final activity = run.container.read(speechActivityProvider);
    await say(tester, 'pause');
    voice.letGo = Completer<void>();
    await tester.tap(_key('pause-voice'));
    await tester.pump();
    await tester.pump();
    expect(voice.listening, isFalse);
    expect(activity.microphoneBusy, isTrue);
    voice.letGo!.complete();
    await tester.pump();
    expect(activity.microphoneBusy, isFalse);
  });

  testWidgets('"not ready" and other words do nothing', (tester) async {
    await open(tester, ['wall_slide']);
    await say(tester, "I'm not ready yet");
    await say(tester, 'that looks hard');
    expect(find.byType(ChangeOverView), findsOneWidget);
    expect(voice.forgets, 0);
  });

  // The listener can report each of these growing transcripts immediately,
  // with no punctuation to tell a question from a command.
  const notReadyResults = [
    'im not quite',
    'im not quite ready',
    'im not quite ready to start',
    'when do i',
    'when do i start',
    'i am almost',
    'i am almost ready',
  ];

  testWidgets('uncertain readiness leaves the run waiting', (tester) async {
    await open(tester, ['wall_slide']);
    for (final words in notReadyResults) {
      voice.hear(words);
      await tester.pump();
      expect(find.byType(ChangeOverView), findsOneWidget, reason: words);
      expect(run.sources, isEmpty, reason: words);
    }
    await say(tester, 'ok im ready');
    expect(run.source.running, isTrue);
  });

  testWidgets('uncertain readiness leaves the run paused', (tester) async {
    await open(tester, ['wall_slide']);
    await say(tester, 'start');
    await say(tester, 'pause');
    for (final words in notReadyResults) {
      voice.hear(words);
      await tester.pump();
      expect(_key('pause-sheet'), findsOneWidget, reason: words);
      expect(run.sources.last.running, isFalse, reason: words);
    }
    await say(tester, 'i can continue');
    expect(_key('pause-sheet'), findsNothing);
    expect(run.source.running, isTrue);
  });

  testWidgets('uncertain readiness leaves the rest running', (tester) async {
    await open(tester, ['wall_slide'], sets: 2);
    await say(tester, 'start');
    await run.play();
    for (final words in notReadyResults) {
      voice.hear(words);
      await tester.pump();
      expect(_key('summary-rest'), findsOneWidget, reason: words);
      expect(find.text('Set 2 of 2 starts in 0:30'), findsOneWidget);
    }
    await say(tester, 'start now');
    expect(_key('summary-rest'), findsNothing);
    expect(run.sources, hasLength(2));
    expect(run.source.running, isTrue);
  });

  testWidgets('the pause sheet switch turns voice off and on', (tester) async {
    await open(tester, ['wall_slide']);
    await say(tester, 'pause');
    expect(_key('pause-voice'), findsOneWidget);
    await tester.tap(_key('pause-voice'));
    await tester.pump();
    await tester.pump();
    expect(voice.listening, isFalse);
    expect(run.container.read(voiceCommandsProvider).value, isFalse);
    await tester.tap(_key('pause-voice'));
    await tester.pump();
    await tester.pump();
    expect(voice.listening, isTrue);
  });

  testWidgets('listening stops when the routine summary shows', (tester) async {
    await open(tester, ['wall_slide']);
    await say(tester, 'ready');
    await run.play();
    await run.leaveSummary();
    await tester.pumpAndSettle();
    expect(find.text('See summary'), findsNothing);
    expect(voice.listening, isFalse);
  });

  testWidgets('a phone that cannot recognise on the device turns voice '
      'off, with a note', (tester) async {
    await open(tester, ['wall_slide']);
    expect(voice.listening, isTrue);
    voice.unavailable();
    await tester.pump();
    await tester.pump();
    expect(run.container.read(voiceCommandsProvider).value, isFalse);
    // A yes stored before this app session that fails again: stored off
    // (D58(a)), so the note does not come back on every start.
    expect(await settings.loadVoiceCommands(), isFalse);
    expect(find.textContaining('cannot recognise speech'), findsOneWidget);
    expect(find.textContaining('close the app'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('"I\'m ready" behind the End routine dialog does nothing; the '
      'dialog is answered by tap', (tester) async {
    await open(tester, ['wall_slide', 'split_squat']);
    await tester.pump(ChangeOverView.tapGuard);
    await tester.tap(_key('change-over-end'));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);
    await say(tester, "I'm ready");
    expect(find.byType(AppDialog), findsOneWidget);
    expect(run.sources, isEmpty);
  });

  testWidgets('"add" stops at the longest rest and says what it added', (
    tester,
  ) async {
    await open(tester, ['wall_slide'], sets: 2);
    await say(tester, 'ready');
    await run.play();
    voice.hear('add 3 minutes');
    await tester.pump();
    expect(find.text('Set 2 of 2 starts in 3:00'), findsOneWidget);
    expect(run.speaker.said, contains('Rest extended by 150 seconds.'));
    // One second ticks away during the gap; "another minute" can only add
    // that second back, and says so.
    await tester.pump(VoiceCommandHost.repeatGap);
    voice.hear('another minute');
    await tester.pump();
    expect(find.text('Set 2 of 2 starts in 3:00'), findsOneWidget);
    expect(run.speaker.said, contains('Rest extended by 1 second.'));
    await tester.pump(VoiceCommandHost.shownFor);
  });

  group('accessibility (NF-8)', () {
    for (final scale in [2.0, 3.0]) {
      testWidgets('the pause sheet with the voice switch at text scale '
          '$scale on a small phone: nothing clipped, every control reachable', (
        tester,
      ) async {
        useScreen(tester, const Size(375, 667), textScale: scale);
        await open(tester, ['wall_slide', 'split_squat']);
        await say(tester, 'pause');
        expect(_key('pause-sheet'), findsOneWidget);
        await expectPageReadable(tester);
        for (final k in ['pause-skip', 'pause-end', 'pause-voice']) {
          await expectReachable(tester, _key(k));
        }
      });

      testWidgets('the first-run question at text scale $scale', (
        tester,
      ) async {
        useScreen(tester, const Size(375, 667), textScale: scale);
        await open(tester, ['wall_slide'], on: null);
        await expectPageReadable(tester);
        await expectReachable(tester, find.text('Use voice'));
        await expectReachable(tester, find.text('Not now'));
      });
    }

    testWidgets('guidelines: the pause sheet with the voice switch, and a '
        'heard command', (tester) async {
      useScreen(tester, tallScreen);
      await open(tester, ['wall_slide']);
      // Mid-set, as the other pause-sheet check: the dimmed change-over
      // text behind a scrim is not what is checked here.
      await say(tester, 'ready');
      voice.hear('pause');
      await tester.pump();
      expect(_key('voice-heard'), findsOneWidget);
      // The chip's own text (it covers the top bar for 2 s, so the bar's
      // text is checked once it has gone).
      final handle = tester.ensureSemantics();
      await expectLater(
        tester,
        meetsGuideline(
          CustomMinimumContrastGuideline(
            finder: find.descendant(
              of: _key('voice-heard'),
              matching: find.byType(Text),
            ),
          ),
        ),
      );
      handle.dispose();
      await tester.pump(VoiceCommandHost.shownFor);
      await expectMeetsGuidelines(tester);
    });

    testWidgets('guidelines: the first-run question', (tester) async {
      useScreen(tester, tallScreen);
      await open(tester, ['wall_slide'], on: null);
      // The dialog's own text and buttons; the screen behind its barrier
      // is dimmed on purpose.
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(
        tester,
        meetsGuideline(
          CustomMinimumContrastGuideline(
            finder: find.descendant(
              of: find.byType(AppDialog),
              matching: find.byType(Text),
            ),
          ),
        ),
      );
      handle.dispose();
    });
  });
}
