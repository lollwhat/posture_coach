import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/history/delete_all_data.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/features/voice/voice_host.dart';
import 'package:posture_coach/features/voice/voice_providers.dart';

import '../../support/coaching_run_driver.dart';
import '../../support/fake_voice_listener.dart';
import '../../support/test_content.dart';

void main() {
  late InMemorySettingsRepository settings;
  late FakeVoiceListener voice;
  final question = find.text('Use voice commands?');

  setUp(() {
    settings = InMemorySettingsRepository(completedOnboarding);
    voice = FakeVoiceListener();
  });

  Future<CoachingRunDriver> answerOnFirstRun(
    WidgetTester tester, {
    required bool on,
    required InMemoryUserDataStore store,
  }) async {
    final run = CoachingRunDriver(tester);
    final container = await run.openRoutine(
      ['wall_slide'],
      store: store,
      settings: settings,
      overrides: [voiceListenerProvider.overrideWithValue(voice)],
    );
    expect(question, findsOneWidget);
    await tapText(tester, on ? 'Use voice' : 'Not now');
    expect(await settings.loadVoiceCommands(), on);
    expect(container.read(voiceCommandsProvider).value, on);
    expect(container.read(voiceCommandsOnProvider), on);
    expect(voice.listening, on);
    routerOf(container).go(Routes.home);
    await tester.pumpAndSettle();
    expect(voice.listening, isFalse);
    return run;
  }

  Future<void> openNextRun(WidgetTester tester, CoachingRunDriver run) async {
    unawaited(
      routerOf(run.container).push<void>(Routes.run, extra: run.request),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<VoiceCommandHost>(find.byType(VoiceCommandHost)).active,
      isTrue,
    );
  }

  for (final wasOn in [true, false]) {
    testWidgets('delete-all asks again when voice was ${wasOn ? 'on' : 'off'} '
        '(HE-3, NF-5, D58)', (tester) async {
      final run = await answerOnFirstRun(
        tester,
        on: wasOn,
        store: InMemoryUserDataStore(),
      );
      final container = run.container;
      final prepared = voice.prepared;

      await container.read(deleteAllDataProvider)();
      await tester.pumpAndSettle();
      expect(await settings.loadVoiceCommands(), isNull);
      expect(locationOf(container), Routes.disclaimer);
      await tapText(tester, disclaimerAccept);
      expect(locationOf(container), Routes.intro);
      await tapKey(tester, 'intro_skip');
      expect(locationOf(container), Routes.home);

      await openNextRun(tester, run);
      expect(voice.prepared, prepared);
      expect(voice.listening, isFalse);
      expect(container.read(voiceCommandsProvider).value, isNull);
      expect(container.read(voiceCommandsOnProvider), isFalse);
      expect(question, findsOneWidget);

      await tapText(tester, 'Use voice');
      expect(question, findsNothing);
      expect(await settings.loadVoiceCommands(), isTrue);
      expect(container.read(voiceCommandsProvider).value, isTrue);
      expect(container.read(voiceCommandsOnProvider), isTrue);
      expect(voice.prepared, greaterThan(prepared));
      expect(voice.listening, isTrue);

      routerOf(container).go(Routes.home);
      await tester.pumpAndSettle();
      await openNextRun(tester, run);
      expect(question, findsNothing);
      expect(voice.listening, isTrue);
    });
  }

  testWidgets('delete-all clears whether voice was chosen this session', (
    tester,
  ) async {
    final run = await answerOnFirstRun(
      tester,
      on: true,
      store: InMemoryUserDataStore(),
    );
    final container = run.container;
    await container.read(deleteAllDataProvider)();

    // Supply a stored choice without answering the in-app question again.
    await settings.saveVoiceCommands(true);
    expect(await container.read(voiceCommandsProvider.future), isTrue);
    final kept = await container
        .read(voiceCommandsProvider.notifier)
        .startFailed();
    expect(kept, isFalse);
    expect(await settings.loadVoiceCommands(), isFalse);
  });

  testWidgets('a failed delete keeps the current voice choice', (tester) async {
    final failure = StateError('Delete failed');
    final run = await answerOnFirstRun(
      tester,
      on: true,
      store: InMemoryUserDataStore(alsoDelete: () async => throw failure),
    );
    final container = run.container;

    await expectLater(
      container.read(deleteAllDataProvider)(),
      throwsA(same(failure)),
    );
    expect(locationOf(container), Routes.home);
    expect(await settings.loadVoiceCommands(), isTrue);
    expect(container.read(voiceCommandsProvider).value, isTrue);
    expect(container.read(voiceCommandsOnProvider), isTrue);
    await openNextRun(tester, run);
    expect(question, findsNothing);
    expect(voice.listening, isTrue);

    // A listening failure still treats the retained yes as a fresh choice.
    voice.unavailable();
    await tester.pumpAndSettle();
    expect(await settings.loadVoiceCommands(), isTrue);
    expect(container.read(voiceCommandsOnProvider), isFalse);
    await tester.pump(const Duration(seconds: 5));
  });
}
