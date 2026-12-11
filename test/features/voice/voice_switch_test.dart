/// The voice-command switch before a run (D58, amended 11 Dec): on the
/// exercise screen and the routine's Ready screen, so voice commands that
/// are off can be turned on again without starting a set first.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/features/routines/ready_screen.dart';
import 'package:posture_coach/features/voice/voice_providers.dart';

import '../../support/accessibility.dart';
import '../../support/fake_voice_listener.dart';
import '../../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  late FakeVoiceListener voice;
  late InMemorySettingsRepository settings;

  setUp(() {
    voice = FakeVoiceListener();
    settings = InMemorySettingsRepository(completedOnboarding);
  });

  /// The app with voice commands [on] (`null`: not asked yet), at [path].
  Future<ProviderContainer> open(
    WidgetTester tester,
    String path, {
    bool? on,
    bool listener = true,
    bool demonstrations = false,
  }) async {
    if (on != null) await settings.saveVoiceCommands(on);
    final container = await pumpApp(
      tester,
      settings: settings,
      demonstrations: demonstrations,
      overrides: [if (listener) voiceListenerProvider.overrideWithValue(voice)],
    );
    routerOf(container).go(path);
    if (demonstrations) {
      // The demonstration loops, so the page never settles: pump by time.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    } else {
      await tester.pumpAndSettle();
    }
    return container;
  }

  bool switchValue(WidgetTester tester) =>
      tester.widget<SwitchListTile>(_key('voice_switch')).value;

  group('the exercise screen', () {
    Finder button() => _key('voice_button');

    /// A screen reader reads it as a labelled on/off button.
    bool toggled(WidgetTester tester) {
      final handle = tester.ensureSemantics();
      final node = tester.getSemantics(button());
      final on = isSemantics(
        label: 'Voice commands',
        isButton: true,
        hasTapAction: true,
        hasToggledState: true,
        isToggled: true,
      ).matches(node, {});
      final off = isSemantics(
        label: 'Voice commands',
        isButton: true,
        hasTapAction: true,
        hasToggledState: true,
        isToggled: false,
      ).matches(node, {});
      handle.dispose();
      expect(on || off, isTrue, reason: 'not a labelled toggle: $node');
      return on;
    }

    testWidgets('its top-bar button turns voice commands that are off on '
        'again; the phone is asked for access only when a run listens', (
      tester,
    ) async {
      useScreen(tester, tallScreen);
      final container = await open(
        tester,
        Routes.exercise('wall_slide'),
        on: false,
      );
      expect(toggled(tester), isFalse);
      await tester.tap(button());
      await tester.pump();
      expect(toggled(tester), isTrue);
      expect(await settings.loadVoiceCommands(), isTrue);
      expect(container.read(voiceCommandsOnProvider), isTrue);
      expect(voice.prepared, 0);

      // Off again.
      await tester.tap(button());
      await tester.pump();
      expect(toggled(tester), isFalse);
      expect(await settings.loadVoiceCommands(), isFalse);
      // Nothing pops up over Start after a tap.
      expect(find.byType(SnackBar), findsNothing);
      expect(
        find.byKey(const ValueKey('start_exercise')).hitTestable(),
        findsOne,
      );
    });

    testWidgets('shows off before the first run; turning it on there is '
        'the answer to the first-run question', (tester) async {
      useScreen(tester, tallScreen);
      await open(tester, Routes.exercise('wall_slide'));
      expect(toggled(tester), isFalse);
      await tester.tap(button());
      await tester.pump();
      // Stored, so the run does not ask ("answered once, it is not asked
      // again" in voice_commands_test.dart) and listens.
      expect(await settings.loadVoiceCommands(), isTrue);
      expect(voice.prepared, 0);
    });

    testWidgets('a build without a listener shows no button', (tester) async {
      useScreen(tester, tallScreen);
      await open(tester, Routes.exercise('wall_slide'), listener: false);
      expect(find.byKey(const ValueKey('start_exercise')), findsOneWidget);
      expect(button(), findsNothing);
    });

    for (final id in ['wall_slide', 'split_squat']) {
      testWidgets('$id at 390 × 844 with the button: the stop note and '
          'Start still on screen without scrolling (D30, D54)', (tester) async {
        useScreen(tester, const Size(390, 844));
        await open(
          tester,
          Routes.exercise(id),
          on: false,
          demonstrations: true,
        );
        expect(tester.takeException(), isNull);
        expect(button().hitTestable(), findsOne);
        // The page does not scroll at all, so the whole stop note shows.
        final list = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(list.position.maxScrollExtent, 0);
        expect(find.byKey(const ValueKey('stop_note')).hitTestable(), findsOne);
        expect(
          find.byKey(const ValueKey('start_exercise')).hitTestable(),
          findsOne,
        );
        expectNoClippedText(tester);
      });
    }

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('at text scale $scale on a small phone the button is '
          'reachable (NF-8)', (tester) async {
        useScreen(tester, smallPhone, textScale: scale);
        await open(tester, Routes.exercise('wall_slide'), on: false);
        await expectPageReadable(tester);
        expect(button().hitTestable(), findsOne);
        await expectMeetsGuidelines(tester);
      });
    }
  });

  group("the routine's Ready screen", () {
    Future<void> openReady(WidgetTester tester, {bool listener = true}) async {
      final container = await open(
        tester,
        Routes.preset('full_routine'),
        on: false,
        listener: listener,
      );
      await scrollAndTap(tester, _key('builder_primary'));
      expect(locationOf(container), Routes.ready);
      expect(find.byType(RoutineReadyScreen), findsOneWidget);
    }

    testWidgets('turns voice commands that are off on again', (tester) async {
      useScreen(tester, tallScreen);
      await openReady(tester);
      expect(switchValue(tester), isFalse);
      await scrollAndTap(tester, _key('voice_switch'));
      await tester.pumpAndSettle();
      expect(switchValue(tester), isTrue);
      expect(await settings.loadVoiceCommands(), isTrue);
    });

    testWidgets('a build without a listener shows no switch', (tester) async {
      useScreen(tester, tallScreen);
      await openReady(tester, listener: false);
      expect(_key('voice_switch'), findsNothing);
    });

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('at text scale $scale on a small phone the switch is '
          'readable and reachable (NF-8)', (tester) async {
        useScreen(tester, smallPhone, textScale: scale);
        await openReady(tester);
        await expectPageReadable(tester);
        await expectReachable(tester, _key('voice_switch'));
        await expectReachable(tester, _key('ready_start'));
        await expectMeetsGuidelines(tester);
      });
    }
  });
}
