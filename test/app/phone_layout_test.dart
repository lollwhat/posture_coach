import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/theme/tokens.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/voice/voice_providers.dart';

import '../support/accessibility.dart';
import '../support/fake_voice_listener.dart';
import '../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _loadFont(WidgetTester tester) async {
  await tester.runAsync(() async {
    await (FontLoader(
      Fonts.manrope,
    )..addFont(rootBundle.load('assets/fonts/Manrope-Variable.ttf'))).load();
  });
}

void main() {
  testWidgets('Home and the exercise stop notes fit the iPhone safe area '
      'with Manrope, the demonstration and voice control', (tester) async {
    await _loadFont(tester);
    useScreen(tester, const Size(390, 844));
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final app = await pumpApp(
      tester,
      demonstrations: true,
      overrides: [voiceListenerProvider.overrideWithValue(FakeVoiceListener())],
    );
    final presets = ['upper_body', 'lower_body', 'full_routine'];
    for (final id in presets) {
      expect(_key('preset_$id').hitTestable(), findsOneWidget);
      expect(_key('preset_edit_$id').hitTestable(), findsOneWidget);
    }
    expect(
      tester.getBottomLeft(_key('no_routines')).dy,
      lessThan(tester.getTopLeft(_key('tab_bar')).dy),
    );
    for (final id in ['wall_slide', 'split_squat']) {
      routerOf(app).go(Routes.exercise(id));
      await tester.pumpAndSettle();
      expect(_key('demonstration_figure'), findsOneWidget);
      expect(_key('voice_button').hitTestable(), findsOneWidget);
      expect(
        tester.getTopLeft(_key('exercise_back')).dy,
        greaterThanOrEqualTo(47),
      );
      final start = tester.getRect(_key('start_exercise'));
      expect(start.bottom, lessThanOrEqualTo(844 - 34));
      expect(tester.getBottomLeft(_key('stop_note')).dy, lessThan(start.top));
      expect(_key('stop_note').hitTestable(), findsOneWidget);
      expectNoClippedText(tester);
    }
  });

  testWidgets('weekday and tabs stay on one line at 3× on a compact phone', (
    tester,
  ) async {
    await _loadFont(tester);
    useScreen(tester, smallPhone, textScale: 3);
    await pumpApp(
      tester,
      overrides: [clockProvider.overrideWithValue(() => DateTime(2026, 12, 9))],
    );
    for (final word in ['Wednesday', 'Home', 'Exercises', 'History']) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(word), matching: find.byType(RichText)),
      );
      expect(
        paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: word.length),
            )
            .map((box) => box.top)
            .toSet(),
        hasLength(1),
        reason: word,
      );
    }
    await expectPageReadable(tester);
  });
}
