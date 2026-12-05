/// Accessibility of onboarding, intake, professional advice, the content stop
/// screens and About (NF-8; there is no separate accessibility requirement):
/// screen-reader labels and order, large text, contrast and tap targets.
///
/// These checks cannot replace a VoiceOver pass on the iPhone.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/accessible_layout.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/intake/intake_screen.dart';
import 'package:posture_coach/features/intake/programme_content.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';

import '../support/accessibility.dart';
import '../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

/// The shipped content, with its real (longer) wording.
Map<String, Object?> _shippedQuestionnaire() =>
    jsonDecode(File(questionnairePath).readAsStringSync())
        as Map<String, Object?>;

/// The shipped questions with the first red flag made urgent, so the urgent
/// advice, which no shipped question reaches, can be shown too.
AssetReader _shippedWithUrgentQuestion() {
  final json = _shippedQuestionnaire();
  final questions = json['redFlagQuestions']! as List<Object?>;
  final first = questions.first! as Map<String, Object?>;
  first['level'] = 'urgent';
  return testAssetReader({questionnairePath: jsonEncode(json)});
}

AssetReader _placeholderContent() => testAssetReader({
  questionnairePath: jsonEncode(testQuestionnaireJson(status: 'placeholder')),
  rulesPath: jsonEncode(testRulesJson()),
});

AssetReader _brokenContent() =>
    testAssetReader({questionnairePath: '{"regions": 3'});

Future<ProviderContainer> _toRedFlags(
  WidgetTester tester, {
  AssetReader? assets,
  bool allowPlaceholder = false,
  String region = 'shoulders',
}) async {
  final container = await pumpApp(
    tester,
    assets: assets,
    allowPlaceholder: allowPlaceholder,
  );
  await scrollAndTap(tester, _key('region_$region'));
  await scrollAndTap(tester, find.text('Continue'));
  return container;
}

/// A screen in scope: how to get there, and the controls a user needs on it.
typedef _Screen = ({
  Future<void> Function(WidgetTester tester) open,
  List<Finder> controls,
});

final _screens = <String, _Screen>{
  'welcome': (
    open: (tester) async {
      await pumpApp(tester, onboarding: const OnboardingRecord());
    },
    controls: [
      find.widgetWithText(FilledButton, "I'm 18 or older and I accept"),
      find.widgetWithText(OutlinedButton, "I'm under 18"),
    ],
  ),
  'under 18': (
    open: (tester) async {
      await pumpApp(tester, onboarding: const OnboardingRecord());
      await scrollAndTap(tester, find.text("I'm under 18"));
    },
    controls: [],
  ),
  'intake: regions': (
    open: (tester) async {
      await pumpApp(tester, assets: testAssetReader());
      await scrollAndTap(tester, _key('region_shoulders'));
    },
    controls: [
      _key('region_shoulders'),
      _key('region_hips'),
      find.widgetWithText(FilledButton, 'Continue'),
    ],
  ),
  'intake: regions, limit reached, developer tools': (
    open: (tester) async {
      await pumpApp(tester, devTools: true);
      await scrollAndTap(tester, _key('region_shoulders'));
      await scrollAndTap(tester, _key('region_hips'));
    },
    controls: [find.widgetWithText(FilledButton, 'Continue')],
  ),
  'intake: red-flag question': (
    open: (tester) async {
      await _toRedFlags(tester, assets: testAssetReader());
    },
    controls: [_key('rf_told_to_limit_yes'), _key('rf_told_to_limit_no')],
  ),
  'intake: second red-flag question, with Back': (
    open: (tester) async {
      await _toRedFlags(tester, assets: testAssetReader());
      await scrollAndTap(tester, _key('rf_told_to_limit_no'));
    },
    controls: [
      _key('rf_injury_or_operation_yes'),
      _key('rf_injury_or_operation_no'),
    ],
  ),
  'intake: about you': (
    open: (tester) async {
      await _toRedFlags(tester, assets: testAssetReader());
      await scrollAndTap(tester, _key('rf_told_to_limit_no'));
      await scrollAndTap(tester, _key('rf_injury_or_operation_no'));
      await scrollAndTap(tester, _key('session_time_ten_minutes'));
    },
    controls: [
      _key('session_time_ten_minutes'),
      _key('session_time_twenty_minutes'),
      _key('session_time_thirty_minutes'),
      find.widgetWithText(FilledButton, 'View my programme'),
    ],
  ),
  'intake: placeholder banner': (
    open: (tester) async {
      await pumpApp(
        tester,
        assets: _placeholderContent(),
        allowPlaceholder: true,
      );
    },
    controls: [
      _key('region_shoulders'),
      find.widgetWithText(FilledButton, 'Continue'),
    ],
  ),
  'advice: urgent': (
    open: (tester) async {
      await _toRedFlags(tester, assets: _shippedWithUrgentQuestion());
      await scrollAndTap(tester, _key('rf_told_to_limit_yes'));
    },
    controls: [],
  ),
  'advice: check first': (
    open: (tester) async {
      await _toRedFlags(tester, assets: testAssetReader());
      await scrollAndTap(tester, _key('rf_told_to_limit_yes'));
    },
    controls: [],
  ),
  'advice: out of scope': (
    open: (tester) async {
      await _toRedFlags(tester, assets: testAssetReader());
      await scrollAndTap(tester, _key('rf_told_to_limit_no'));
      await scrollAndTap(tester, _key('rf_injury_or_operation_yes'));
    },
    controls: [],
  ),
  'advice: placeholder banner': (
    open: (tester) async {
      await _toRedFlags(
        tester,
        assets: _placeholderContent(),
        allowPlaceholder: true,
      );
      await scrollAndTap(tester, _key('rf1_yes'));
    },
    controls: [],
  ),
  'content not ready': (
    open: (tester) async {
      await pumpApp(tester, assets: _placeholderContent());
    },
    controls: [],
  ),
  'content load failed': (
    open: (tester) async {
      await pumpApp(tester, assets: _brokenContent());
    },
    controls: [],
  ),
  'about': (
    open: (tester) async {
      final container = await pumpApp(tester);
      unawaited(routerOf(container).push<void>(Routes.about));
      await tester.pumpAndSettle();
    },
    controls: [find.byType(BackButton)],
  ),
};

void main() {
  final platforms = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  group('tap targets, labels and contrast (NF-8)', () {
    for (final MapEntry(key: name, value: screen) in _screens.entries) {
      testWidgets(name, (tester) async {
        useScreen(tester, tallScreen);
        await screen.open(tester);
        for (final control in screen.controls) {
          expect(control, findsOneWidget);
        }
        await expectMeetsGuidelines(tester);
      }, variant: platforms);
    }
  });

  group('large text on a small phone (NF-8)', () {
    for (final scale in [1.0, 2.0, 3.0]) {
      for (final MapEntry(key: name, value: screen) in _screens.entries) {
        testWidgets(
          '$name at text scale $scale',
          (tester) async {
            useScreen(tester, smallPhone, textScale: scale);
            await screen.open(tester);
            await expectPageReadable(tester);
            for (final control in screen.controls) {
              await expectReachable(tester, control);
            }
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );
      }
    }

    testWidgets('at standard text sizes the next-step button stays on screen '
        'without scrolling', (tester) async {
      useScreen(tester, smallPhone, textScale: 1.35);
      await pumpApp(tester, assets: testAssetReader());
      expect(find.text('Continue').hitTestable(), findsOneWidget);
    });

    testWidgets('each intake page opens at its top, even after scrolling to '
        'the bottom of the one before', (tester) async {
      useScreen(tester, smallPhone, textScale: 3);
      await pumpApp(tester, assets: testAssetReader());
      ScrollPosition position() =>
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;

      await scrollAndTap(tester, _key('region_shoulders'));
      await scrollAndTap(tester, find.text('Continue'));
      expect(position().pixels, 0);
      await scrollAndTap(tester, _key('rf_told_to_limit_no'));
      expect(position().pixels, 0);
      await scrollAndTap(tester, _key('rf_injury_or_operation_no'));
      expect(position().pixels, 0);
    });
  });

  group('screen reader (NF-8)', () {
    SemanticsData semanticsOf(WidgetTester tester, Finder finder) =>
        tester.getSemantics(finder).getSemanticsData();

    final headings = <String, List<String>>{
      'welcome': ['Welcome to Posture Coach'],
      'under 18': ['This app is for adults'],
      'intake: regions': ['What would you like to work on?'],
      'advice: check first': ['Please speak to a professional first'],
      'advice: urgent': ['Please get urgent medical help now'],
      'content not ready': ['Content not ready'],
      'content load failed': ["The app can't continue"],
      'intake: about you': ['How much time do you have for each session?'],
      'about': ['About and credits', 'Credits'],
    };
    for (final MapEntry(key: name, value: titles) in headings.entries) {
      testWidgets('$name: titles are headings', (tester) async {
        final handle = tester.ensureSemantics();
        useScreen(tester, tallScreen);
        await _screens[name]!.open(tester);
        for (final title in titles) {
          expect(
            semanticsOf(tester, find.text(title)).flagsCollection.isHeader,
            isTrue,
            reason: title,
          );
        }
        handle.dispose();
      });
    }

    testWidgets('each red-flag answer is read with its question, and the '
        'question is announced when it changes (IQ-2)', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _toRedFlags(tester);

      for (var number = 1; number <= 3; number++) {
        final question = 'Test safety question $number';
        for (final (id, answer) in [('yes', 'Yes'), ('no', 'No')]) {
          final data = semanticsOf(tester, _key('rf${number}_$id'));
          expect(data.label, '$answer. Answer to: $question');
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.hasAction(SemanticsAction.tap), isTrue);
        }
        final spoken = semanticsOf(tester, find.text(question));
        expect(spoken.label, 'Question $number of 3\n$question');
        expect(spoken.flagsCollection.isHeader, isTrue);
        expect(spoken.flagsCollection.isLiveRegion, isTrue);

        if (number < 3) await scrollAndTap(tester, _key('rf${number}_no'));
      }
      handle.dispose();
    });

    testWidgets('the chosen answer is read as selected, with its question', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _toRedFlags(tester);
      await answerRedFlagsNo(tester);
      await scrollAndTap(tester, _key('time_long'));

      final chosen = semanticsOf(tester, _key('time_long'));
      expect(chosen.label, 'Long session. Answer to: Test time question');
      expect(chosen.flagsCollection.isSelected, Tristate.isTrue);
      expect(
        semanticsOf(tester, _key('time_short')).flagsCollection.isSelected,
        Tristate.isFalse,
      );
      handle.dispose();
    });

    testWidgets('a heading is its own item, apart from the text beside it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      // Inside one list item, where neighbouring texts are otherwise merged.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: const [
                Column(children: [ScreenHeading('A title'), Text('Some text')]),
              ],
            ),
          ),
        ),
      );

      final heading = semanticsOf(tester, find.text('A title'));
      expect(heading.label, 'A title');
      expect(heading.flagsCollection.isHeader, isTrue);
      expect(
        semanticsOf(tester, find.text('Some text')).flagsCollection.isHeader,
        isFalse,
      );
      handle.dispose();
    });

    testWidgets('the welcome page is read top to bottom', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _screens['welcome']!.open(tester);

      expect(readingOrder(tester), [
        'Welcome to Posture Coach',
        startsWith('Posture Coach guides you'),
        startsWith('It is not a medical device'),
        startsWith('If you are in pain'),
        startsWith('Posture Coach is for adults'),
        "I'm 18 or older and I accept",
        "I'm under 18",
      ]);
      handle.dispose();
    });

    testWidgets('a red-flag page is read: Back, step, title, question, then '
        'its answers', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _toRedFlags(tester);

      expect(readingOrder(tester), [
        'Back',
        'Step 2 of 3',
        'Delete all my data',
        'A few safety questions',
        'Question 1 of 3\nTest safety question 1',
        'Yes. Answer to: Test safety question 1',
        'No. Answer to: Test safety question 1',
      ]);
      handle.dispose();
    });

    testWidgets('headings and paragraphs are read one at a time', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      final expected = <String, List<Object>>{
        'intake: regions': [
          'Step 1 of 3',
          'Delete all my data',
          'What would you like to work on?',
          'Choose 1 or 2 areas.',
          'Shoulders and upper back',
          'Hips',
          'Continue',
        ],
        'advice: check first': [
          'Please speak to a professional first',
          startsWith('From your answer'),
          startsWith('No programme has been created'),
        ],
        'under 18': [
          'This app is for adults',
          startsWith('Posture Coach was designed'),
          startsWith('If something about your posture'),
        ],
        'content not ready': [
          'Content not ready',
          startsWith('The questions and exercises'),
        ],
        'content load failed': [
          "The app can't continue",
          startsWith("The app's questions and exercises"),
          // Developer detail, shown in debug builds only.
          startsWith('FormatException'),
        ],
        'about': [
          'Back',
          'About and credits',
          'Credits',
          startsWith('Contains public sector information'),
          // V1: the bundled fonts' licence credit (visual design spec 3).
          startsWith('Fonts: Inter'),
        ],
      };
      for (final MapEntry(key: name, value: order) in expected.entries) {
        // A fresh app for each page.
        await tester.pumpWidget(const SizedBox());
        await _screens[name]!.open(tester);
        expect(readingOrder(tester), order, reason: name);
      }
      handle.dispose();
    });

    testWidgets('the urgent warning icon is decorative: the advice is read '
        'from its title on', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _screens['advice: urgent']!.open(tester);

      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(readingOrder(tester).first, 'Please get urgent medical help now');
      expect(
        tester.semantics.simulatedAccessibilityTraversal().where(
          (n) => n.getSemanticsData().flagsCollection.isImage,
        ),
        isEmpty,
      );
      handle.dispose();
    });

    testWidgets('the loading spinner has a label', (tester) async {
      final handle = tester.ensureSemantics();
      final never = Completer<String>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            assetReaderProvider.overrideWithValue((_) => never.future),
          ],
          child: const MaterialApp(home: IntakeGateScreen()),
        ),
      );
      await tester.pump();

      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      handle.dispose();
    });
  });

  group('theme contrast, WCAG AA (NF-8)', () {
    double ratio(Color a, Color b) {
      final (la, lb) = (a.computeLuminance(), b.computeLuminance());
      final (light, dark) = la > lb ? (la, lb) : (lb, la);
      return (light + 0.05) / (dark + 0.05);
    }

    testWidgets('text pairs reach 4.5:1 and control outlines 3:1', (
      tester,
    ) async {
      await pumpApp(tester);
      final scheme = Theme.of(
        tester.element(find.byType(IntakeScreen)),
      ).colorScheme;

      final text = {
        'body text': (scheme.onSurface, scheme.surface),
        'secondary text': (scheme.onSurfaceVariant, scheme.surface),
        'filled button': (scheme.onPrimary, scheme.primary),
        'outlined button and selected answer': (scheme.primary, scheme.surface),
        'urgent title': (scheme.error, scheme.surface),
        'placeholder banner': (scheme.onErrorContainer, scheme.errorContainer),
      };
      for (final MapEntry(key: what, value: (fg, bg)) in text.entries) {
        expect(ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: what);
      }
      final controls = {
        'outlined button border': (scheme.outline, scheme.surface),
        'unchecked box and radio': (scheme.onSurfaceVariant, scheme.surface),
        'checked box': (scheme.primary, scheme.surface),
        'warning icon': (scheme.error, scheme.surface),
      };
      for (final MapEntry(key: what, value: (fg, bg)) in controls.entries) {
        expect(ratio(fg, bg), greaterThanOrEqualTo(3), reason: what);
      }
    });
  });
}
