/// The live step's widgets (M11 PR 2, visual design spec section 4):
/// `LiveTopBar`, `RepCounter` (`RepCounterView`) and `CueBanner`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/widgets/cue_banner.dart';
import 'package:posture_coach/app/widgets/rep_counter.dart';
import 'package:posture_coach/features/coaching/live_top_bar.dart';

import '../../support/accessibility.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(
      backgroundColor: CoachColors.d54.camera,
      body: Padding(padding: const EdgeInsets.all(12), child: child),
    ),
  ),
);

const _longCue =
    'Wait, one elbow is lower. Keep them level, if it feels comfortable.';

/// The [texts] lie wholly inside the rep ring's stroke.
void expectInsideRing(WidgetTester tester, List<String> texts) {
  final ring = tester.getRect(find.byKey(const Key('rep-counter')));
  final content = texts
      .map((t) => tester.getRect(find.text(t)))
      .reduce((a, b) => a.expandToInclude(b));
  for (final corner in [
    content.topLeft,
    content.topRight,
    content.bottomLeft,
    content.bottomRight,
  ]) {
    expect(
      (corner - ring.center).distance,
      lessThanOrEqualTo(ring.width / 2 - RepCounterView.strokeWidth),
    );
  }
}

void main() {
  group('CueBanner', () {
    Icon dotIcon(WidgetTester tester) => tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('cue-banner-dot')),
        matching: find.byType(Icon),
      ),
    );

    testWidgets('a form cue and a prompt differ by icon as well as colour '
        '(principle 2)', (tester) async {
      await _pump(
        tester,
        const CueBanner(text: 'x', kind: CueBannerKind.formCue),
      );
      final cueIcon = dotIcon(tester).icon;
      final cueDot = tester.widget<Container>(
        find.byKey(const Key('cue-banner-dot')),
      );
      await _pump(
        tester,
        const CueBanner(text: 'x', kind: CueBannerKind.prompt),
      );
      final promptDot = tester.widget<Container>(
        find.byKey(const Key('cue-banner-dot')),
      );
      expect(dotIcon(tester).icon, isNot(cueIcon));
      expect(
        (promptDot.decoration! as BoxDecoration).color,
        isNot((cueDot.decoration! as BoxDecoration).color),
      );
    });

    testWidgets('the form cue dot is amber, never red or green (principle '
        '1)', (tester) async {
      await _pump(
        tester,
        const CueBanner(text: 'x', kind: CueBannerKind.formCue),
      );
      final dot = tester.widget<Container>(
        find.byKey(const Key('cue-banner-dot')),
      );
      final hue = HSVColor.fromColor(
        (dot.decoration! as BoxDecoration).color!,
      ).hue;
      expect(hue, inInclusiveRange(25, 50));
    });

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('long text wraps and is never cut short at text scale '
          '$scale on a small phone', (tester) async {
        useScreen(tester, smallPhone, textScale: scale);
        // In a scroll view, as on the live step: at 3x the text alone is
        // taller than this phone.
        await _pump(
          tester,
          const SingleChildScrollView(
            child: CueBanner(text: _longCue, kind: CueBannerKind.formCue),
          ),
        );
        expect(find.text(_longCue), findsOneWidget);
        expectNoClippedText(tester);
      });
    }

    testWidgets('meets the contrast and label guidelines', (tester) async {
      useScreen(tester, tallScreen);
      await _pump(
        tester,
        const Column(
          children: [
            CueBanner(text: _longCue, kind: CueBannerKind.formCue),
            CueBanner(text: 'Step back.', kind: CueBannerKind.prompt),
          ],
        ),
      );
      await expectMeetsGuidelines(tester);
    });
  });

  group('RepCounterView', () {
    testWidgets(
      'only active rep increases pulse, with one immediate live label',
      (tester) async {
        double scale() => tester
            .widget<Transform>(find.byKey(const Key('rep-counter-pulse')))
            .transform
            .entry(0, 0);
        Future<void> count(int n, {bool active = true}) =>
            _pump(tester, RepCounterView.reps(count: n, active: active));
        for (final seconds in [1, 2]) {
          await _pump(
            tester,
            RepCounterView.hold(seconds: seconds, active: true),
          );
          expect(scale(), 1);
        }
        await count(9);
        expect(scale(), 1);
        await count(10);
        expect(scale(), lessThan(1));
        expect(find.bySemanticsLabel('10 reps'), findsOneWidget);
        expect(find.bySemanticsLabel('9 reps'), findsNothing);
        await tester.pumpAndSettle();
        await count(10);
        expect(scale(), 1);
        await count(0);
        expect(scale(), 1);
        await count(1, active: false);
        expect(scale(), 1);
        await count(2);
        expect(scale(), 1);
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await count(3);
        expect(scale(), 1);
        expect(find.bySemanticsLabel('3 reps'), findsOneWidget);
      },
    );

    double ring(WidgetTester tester) => tester
        .widget<CircularProgressIndicator>(
          find.byKey(const Key('rep-counter-ring')),
        )
        .value!;

    testWidgets('fills the ring toward the target and reads as one live '
        'item', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        RepCounterView.reps(count: 4, target: 10, active: true),
      );
      expect(ring(tester), closeTo(0.4, 1e-9));
      expect(find.text('4'), findsOneWidget);
      expect(find.text('of 10'), findsOneWidget);
      final node = find.bySemanticsLabel('4 of 10 reps');
      expect(node, findsOneWidget);
      expect(tester.getSemantics(node).flagsCollection.isLiveRegion, isTrue);
      expect(find.bySemanticsLabel('4'), findsNothing);
      handle.dispose();
    });

    testWidgets('without a target the ring stays empty', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, RepCounterView.reps(count: 3, active: true));
      expect(ring(tester), 0);
      expect(find.text('reps'), findsOneWidget);
      expect(find.bySemanticsLabel('3 reps'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('past the target the ring is full, not over', (tester) async {
      await _pump(
        tester,
        RepCounterView.reps(count: 11, target: 10, active: true),
      );
      expect(ring(tester), 1);
    });

    testWidgets('a hold shows m:ss and is not a live region', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        RepCounterView.hold(seconds: 12, targetSeconds: 30, active: true),
      );
      expect(find.text('0:12'), findsOneWidget);
      expect(find.text('of 0:30'), findsOneWidget);
      expect(ring(tester), closeTo(0.4, 1e-9));
      final node = find.bySemanticsLabel('0:12 of 0:30 held');
      expect(tester.getSemantics(node).flagsCollection.isLiveRegion, isFalse);
      handle.dispose();
    });

    testWidgets('the count keeps its size at large text; "of 10" grows and '
        'the ring grows to hold it', (tester) async {
      Future<(Size, Size, Size)> sizes(double scale) async {
        useScreen(tester, smallPhone, textScale: scale);
        await _pump(
          tester,
          Center(
            child: RepCounterView.reps(count: 4, target: 10, active: true),
          ),
        );
        return (
          tester.getSize(find.text('4')),
          tester.getSize(find.text('of 10')),
          tester.getSize(find.byKey(const Key('rep-counter'))),
        );
      }

      final (count1, sub1, ring1) = await sizes(1);
      final (count3, sub3, ring3) = await sizes(3);
      expect(count3, count1);
      expect(sub3.height, greaterThan(sub1.height * 2));
      expect(ring1.width, RepCounterView.minDiameter);
      expect(ring3.width, greaterThan(ring1.width));
      // The count and "of 10" stay inside the ring.
      final ring = tester.getRect(find.byKey(const Key('rep-counter')));
      final content = tester
          .getRect(find.text('4'))
          .expandToInclude(tester.getRect(find.text('of 10')));
      for (final corner in [content.topLeft, content.bottomRight]) {
        expect(
          (corner - ring.center).distance,
          lessThanOrEqualTo(ring.width / 2 - RepCounterView.strokeWidth),
        );
      }
      expectNoClippedText(tester);
    });

    testWidgets('where "of 0:30" cannot fit inside a ring the screen has '
        'room for, it goes under the ring, whole', (tester) async {
      useScreen(tester, smallPhone, textScale: 3);
      await _pump(
        tester,
        Center(
          child: RepCounterView.hold(
            seconds: 599,
            targetSeconds: 600,
            active: true,
          ),
        ),
      );
      final ring = tester.getRect(find.byKey(const Key('rep-counter')));
      expect(ring.width, lessThanOrEqualTo(smallPhone.width));
      expectInsideRing(tester, ['9:59']);
      expect(
        tester.getRect(find.text('of 10:00')).top,
        greaterThanOrEqualTo(ring.bottom),
      );
      expectNoClippedText(tester);
    });

    testWidgets('muted while not counting', (tester) async {
      await _pump(tester, RepCounterView.reps(count: 0, active: false));
      final style = tester.widget<Text>(find.text('0')).style!;
      expect(style.color, CoachColors.d54.onCameraMuted);
    });
  });

  group('LiveTopBar', () {
    testWidgets('Stop and the privacy toggle call back', (tester) async {
      var stopped = 0;
      bool? privacy;
      await _pump(
        tester,
        LiveTopBar(
          onStop: () => stopped++,
          privacyOn: false,
          onPrivacyChanged: (on) => privacy = on,
        ),
      );
      await tester.tap(find.text('Stop'));
      await tester.tap(find.text('Skeleton only'));
      expect(stopped, 1);
      expect(privacy, isTrue);
    });

    testWidgets('meets the tap target, label and contrast guidelines', (
      tester,
    ) async {
      useScreen(tester, tallScreen);
      for (final on in [false, true]) {
        await _pump(
          tester,
          LiveTopBar(onStop: () {}, privacyOn: on, onPrivacyChanged: (_) {}),
        );
        await expectMeetsGuidelines(tester);
      }
    });

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('fits a small phone at text scale $scale, wrapping rather '
          'than squeezing', (tester) async {
        useScreen(tester, smallPhone, textScale: scale);
        await _pump(
          tester,
          LiveTopBar(onStop: () {}, privacyOn: false, onPrivacyChanged: (_) {}),
        );
        expectNoClippedText(tester);
        for (final label in ['Stop', 'Skeleton only']) {
          await expectReachable(tester, find.text(label));
        }
      });
    }
  });
}
