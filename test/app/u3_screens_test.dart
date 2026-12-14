/// U3: the disclaimer, About, the camera-privacy note, the setup step and
/// the camera-denied step on the D54 white page. Each fits a 390 x 844
/// phone without scrolling at the default text size, and at larger text on
/// a 375 x 667 phone it scrolls but never clips or overflows (sprint spec
/// "Rules for every module"). The safety text keeps full contrast.
library;

import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/widgets/app_dialog.dart';
import 'package:posture_coach/app/widgets/buttons.dart';
import 'package:posture_coach/app/widgets/note_page.dart';
import 'package:posture_coach/app/widgets/pose_figure.dart';
import 'package:posture_coach/features/coaching/setup_illustration.dart';
import 'package:posture_coach/features/about/about_screen.dart';
import 'package:posture_coach/features/history/delete_all_data.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';

import '../support/accessibility.dart';
import '../support/coaching_run_driver.dart';
import '../support/test_content.dart';

const _phone = Size(390, 844);
const _smallPhone = Size(375, 667);

/// The 390 x 844 iPhones' safe areas (status bar and home indicator), so
/// "fits without scrolling" means on the phone, not only in a bare view.
void _iPhoneSafeArea(WidgetTester tester) =>
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);

/// How to reach a screen, a text only it shows, and its main action (for
/// About and its pages, which have none, the last item).
typedef _Screen = ({
  Future<void> Function(WidgetTester tester) open,
  String marker,
  Finder action,
});

final _screens = <String, _Screen>{
  'disclaimer': (
    open: (tester) async {
      await pumpApp(tester, onboarding: const OnboardingRecord());
      await tester.pumpAndSettle();
    },
    marker: disclaimerTitle,
    action: find.byKey(const ValueKey('accept_disclaimer')),
  ),
  'about': (
    open: (tester) async {
      // About holds Delete all my data, which reads providers (D62).
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: buildAppTheme(), home: const AboutScreen()),
        ),
      );
    },
    // The heading: at large text the lazy list has not built Credits yet
    // (one row more since D62).
    marker: 'About and credits',
    action: find.byKey(const ValueKey('about_licences')),
  ),
  'about: safety advice': (
    open: (tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: buildAppTheme(), home: const AboutSafetyScreen()),
      );
    },
    marker: 'Safety advice',
    action: find.text(disclaimerPoints.last),
  ),
  'about: privacy': (
    open: (tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: buildAppTheme(), home: const AboutPrivacyScreen()),
      );
    },
    marker: 'Privacy',
    action: find.text(aboutStorageStatement),
  ),
  'camera-privacy note': (
    open: (tester) async {
      final run = CoachingRunDriver(tester);
      await run.openExercise(
        onboarding: const OnboardingRecord(disclaimerAccepted: true),
      );
      await run.start();
    },
    marker: 'Your camera stays private',
    action: find.byKey(const Key('camera-privacy-continue')),
  ),
  'setup step': (
    open: (tester) async {
      final run = CoachingRunDriver(tester);
      await run.openExercise();
      await run.start();
    },
    marker: 'Set up',
    action: find.widgetWithText(PrimaryButton, "I'm set up"),
  ),
  'camera-denied step': (
    open: (tester) async {
      final run = CoachingRunDriver(tester);
      await run.openExercise();
      await run.start();
      run.source.denyAccess = true;
      // Checks the button is reachable, then taps it.
      await scrollAndTap(tester, find.text("I'm set up"));
    },
    marker: 'Camera access is off',
    action: find.widgetWithText(PrimaryButton, 'Try again'),
  ),
};

/// The [NotePage]'s own list: the screens behind it hold other scrollables.
ScrollPosition _pagePosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(NotePage),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// Draws text in Manrope rather than the test font, whose every glyph is a
/// square as wide as the font size: "fits without scrolling" is about the
/// real font's line breaks.
Future<void> _loadManrope() async {
  final bytes = File('assets/fonts/Manrope-Variable.ttf').readAsBytesSync();
  await (FontLoader(
    'Manrope',
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

void main() {
  setUpAll(_loadManrope);

  for (final id in ['wall_slide', 'split_squat']) {
    testWidgets('PP-1: $id shows the required framing and fits the phone', (
      tester,
    ) async {
      useScreen(tester, _phone);
      _iPhoneSafeArea(tester);
      final run = CoachingRunDriver(tester);
      await run.openExercise(exerciseId: id);
      await run.start();
      final art = find.byType(SetupIllustration);
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: art, matching: find.byType(CustomPaint)),
      );
      final figure = paint.foregroundPainter! as PoseFigurePainter;
      final points = figure.points;
      expect(figure.mirror, isTrue);
      if (id == 'wall_slide') {
        expect(find.bySemanticsLabel(RegExp('Front view')), findsOneWidget);
        expect(figure.farSide, isNull);
        for (final wrist in [Joint.leftWrist, Joint.rightWrist]) {
          expect(points[wrist]!.y, lessThan(points[Joint.nose]!.y));
        }
      } else {
        expect(find.bySemanticsLabel(RegExp('Side view')), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('Left foot in front')),
          findsOneWidget,
        );
        expect(figure.farSide, Side.right);
        // In the mirrored preview the profile faces right.
        expect(points[Joint.leftAnkle]!.x, lessThan(points[Joint.leftHip]!.x));
        expect(
          points[Joint.rightAnkle]!.x,
          greaterThan(points[Joint.rightHip]!.x),
        );
      }
      expect(_pagePosition(tester).maxScrollExtent, 0);
      await expectMeetsGuidelines(tester);
    });

    testWidgets(
      'PP-1: $id keeps the privacy text and action accessible at 3x',
      (tester) async {
        useScreen(tester, smallPhone, textScale: 3);
        final run = CoachingRunDriver(tester);
        await run.openExercise(exerciseId: id);
        await run.start();
        await expectPageReadable(tester);
        await tester.scrollUntilVisible(
          find.textContaining('Nothing from the camera'),
          200,
        );
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel(RegExp('Nothing from the camera')),
          findsOneWidget,
        );
        expect(find.text("I'm set up").hitTestable(), findsOneWidget);
      },
    );
  }

  for (final MapEntry(key: name, value: screen) in _screens.entries) {
    group(name, () {
      testWidgets('is a D54 note page that fits 390 x 844 without scrolling '
          'and meets the guidelines', (tester) async {
        useScreen(tester, _phone);
        _iPhoneSafeArea(tester);
        await screen.open(tester);
        expect(find.byType(NotePage), findsOneWidget);
        expect(find.text(screen.marker), findsOneWidget);
        expect(_pagePosition(tester).maxScrollExtent, 0);
        expect(screen.action.hitTestable(), findsOneWidget);
        expectNoClippedText(tester);
        await expectMeetsGuidelines(tester);
      });

      for (final scale in [2.0, 3.0]) {
        testWidgets('at text size x$scale on 375 x 667 it scrolls without '
            'clipping and the action is reachable', (tester) async {
          useScreen(tester, _smallPhone, textScale: scale);
          await screen.open(tester);
          expect(find.text(screen.marker), findsOneWidget);
          await expectPageReadable(tester);
          await expectReachable(tester, screen.action);
        });
      }
    });
  }

  testWidgets('the disclaimer keeps every safety line, at full contrast', (
    tester,
  ) async {
    useScreen(tester, _phone);
    await _screens['disclaimer']!.open(tester);
    final ink = buildAppTheme().colorScheme.onSurface;
    for (final line in [disclaimerIntro, ...disclaimerPoints]) {
      expect(find.text(line), findsOneWidget);
      expect(tester.widget<Text>(find.text(line)).style?.color, ink);
    }
  });

  group('AppDialog primaryConfirm', () {
    Future<void> open(WidgetTester tester, {required bool primary}) async {
      // Small enough that the dialog covers the button that opened it.
      useScreen(tester, smallPhone);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showAppDialog(
                    context,
                    title: 'Delete all your data?',
                    message: 'It cannot be undone.',
                    confirmLabel: 'Delete',
                    primaryConfirm: primary,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    testWidgets('makes confirm the black main button', (tester) async {
      await open(tester, primary: true);
      expect(find.widgetWithText(PrimaryButton, 'Delete'), findsOneWidget);
      expect(find.widgetWithText(SecondaryButton, 'Cancel'), findsOneWidget);
      await expectMeetsGuidelines(tester);
    });

    testWidgets('delete all data uses it', (tester) async {
      useScreen(tester, smallPhone);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => confirmAndDeleteAllData(context, ref),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(PrimaryButton, 'Delete'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('leaves confirm grey by default', (tester) async {
      await open(tester, primary: false);
      expect(find.widgetWithText(PrimaryButton, 'Delete'), findsNothing);
      expect(find.widgetWithText(SecondaryButton, 'Delete'), findsOneWidget);
    });
  });
}
