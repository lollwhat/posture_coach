/// The first-run intro (D62): three cards after the disclaimer, shown once,
/// skippable, before Home.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/coaching/camera_privacy_note.dart';
import 'package:posture_coach/features/home/home_screen.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';
import 'package:posture_coach/features/onboarding/intro_copy.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/onboarding_screens.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../../support/accessibility.dart';
import '../../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

const _due = OnboardingRecord(disclaimerAccepted: true, introDue: true);

void main() {
  late InMemorySettingsRepository settings;
  setUp(() => settings = InMemorySettingsRepository());

  /// A first launch: the disclaimer, accepted.
  Future<ProviderContainer> acceptDisclaimer(WidgetTester tester) async {
    final container = await pumpApp(
      tester,
      onboarding: const OnboardingRecord(),
      settings: settings,
    );
    await tapText(tester, disclaimerAccept);
    return container;
  }

  /// A new app start that reads the stored record.
  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await pumpApp(
      tester,
      onboarding: await settings.loadOnboarding(),
      settings: settings,
    );
  }

  testWidgets('follows the disclaimer; Next goes through the three cards and '
      'Get started goes home and is stored', (tester) async {
    final container = await acceptDisclaimer(tester);
    expect(locationOf(container), Routes.intro);
    expect(find.byType(IntroScreen), findsOneWidget);
    for (final (i, card) in introCards.indexed) {
      expect(find.text(card.title), findsOneWidget, reason: card.title);
      expect(find.text(card.body), findsOneWidget, reason: card.title);
      final last = i == introCards.length - 1;
      expect(find.text(last ? introDone : introNext), findsOneWidget);
      expect(_key('intro_skip').hitTestable(), last ? findsNothing : findsOne);
      await tapKey(tester, 'intro_next');
    }
    expect(locationOf(container), Routes.home);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(
      await settings.loadOnboarding(),
      const OnboardingRecord(disclaimerAccepted: true),
    );
  });

  testWidgets('a swipe moves to the next card', (tester) async {
    await pumpApp(tester, onboarding: _due, settings: settings);
    expect(find.text(introCards[0].title), findsOneWidget);
    await tester.fling(_key('intro_pages'), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text(introCards[1].title), findsOneWidget);
    expect(find.text(introCards[0].title), findsNothing);
  });

  testWidgets('Skip on the first card goes home, and the intro is not shown '
      'again after a restart', (tester) async {
    await acceptDisclaimer(tester);
    await tapKey(tester, 'intro_skip');
    expect(find.byType(HomeScreen), findsOneWidget);
    await restart(tester);
    expect(find.byType(IntroScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('the app closed during the intro shows it again on the next '
      'start', (tester) async {
    await acceptDisclaimer(tester);
    expect(find.byType(IntroScreen), findsOneWidget);
    await restart(tester);
    expect(find.byType(IntroScreen), findsOneWidget);
  });

  testWidgets('an install that accepted the disclaimer before the intro '
      'existed goes straight home', (tester) async {
    await pumpApp(
      tester,
      onboarding: const OnboardingRecord(disclaimerAccepted: true),
    );
    expect(find.byType(IntroScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('a second tap on "I understand" during the page change does '
      'not skip the intro unread', (tester) async {
    await pumpApp(
      tester,
      onboarding: const OnboardingRecord(),
      settings: settings,
    );
    await tester.pumpAndSettle();
    final button = tester.getCenter(find.text(disclaimerAccept));
    await tester.tapAt(button);
    await tester.pump();
    // Still inside the intro's fade-in (onboardingTransition): the same
    // spot is now the intro's Next button.
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(button);
    await tester.pumpAndSettle();
    expect(find.byType(IntroScreen), findsOneWidget);
    expect(find.text(introCards[0].title), findsOneWidget);
    expect((await settings.loadOnboarding()).introDue, isTrue);
  });

  test('the last card is the camera-privacy statement word for word (NF-4), '
      'and the copy names the front camera, voice commands and distance', () {
    expect(introCards, hasLength(3));
    expect(introCards[2].body, cameraPrivacyStatement);
    expect(introCards[0].body, contains('2 metres'));
    expect(introCards[0].body, contains('front camera'));
    expect(introCards[1].body, contains("I'm ready"));
    expect(introCards[1].body, contains('pause'));
  });

  testWidgets('each card fits a 390 x 844 iPhone without scrolling, with '
      'Skip and Next on screen (Manrope, safe areas)', (tester) async {
    final bytes = File('assets/fonts/Manrope-Variable.ttf').readAsBytesSync();
    await (FontLoader(
      'Manrope',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    useScreen(tester, const Size(390, 844));
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    await pumpApp(tester, onboarding: _due, settings: settings);
    for (var i = 0; i < introCards.length; i++) {
      final scroll = find.descendant(
        of: _key('intro_card_$i'),
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scroll).position.maxScrollExtent,
        0,
        reason: 'card $i',
      );
      expectNoClippedText(tester);
      expect(_key('intro_next').hitTestable(), findsOneWidget);
      if (i < introCards.length - 1) {
        expect(_key('intro_skip').hitTestable(), findsOneWidget);
        await tapKey(tester, 'intro_next');
      }
    }
  });

  testWidgets('at three times the text size on a small phone a card '
      'scrolls instead of overflowing', (tester) async {
    useScreen(tester, smallPhone, textScale: 3);
    await pumpApp(tester, onboarding: _due, settings: settings);
    for (var i = 0; i < introCards.length; i++) {
      final scroll = find.descendant(
        of: _key('intro_card_$i'),
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scroll).position.maxScrollExtent,
        greaterThan(0),
        reason: 'card $i',
      );
      await expectPageReadable(tester);
      await expectReachable(tester, find.text(introCards[i].body));
      if (i < introCards.length - 1) await tapKey(tester, 'intro_next');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the dots read which card shows', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, onboarding: _due, settings: settings);
    expect(tester.getSemantics(_key('intro_dots')).label, 'Card 1 of 3');
    await tapKey(tester, 'intro_next');
    expect(tester.getSemantics(_key('intro_dots')).label, 'Card 2 of 3');
    handle.dispose();
  });
}
