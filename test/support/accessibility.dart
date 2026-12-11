/// Helpers for the accessibility tests (NF-8): Flutter's guidelines, a
/// contrast check that also covers merged semantics nodes, and large-text
/// checks on a small phone.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The smallest phone checked, in points.
const smallPhone = Size(320, 568);

/// A screen tall enough to show a whole page at once. The guidelines only
/// check what is on screen.
const tallScreen = Size(390, 2400);

void useScreen(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// Every enabled text, found by widget rather than by semantics label.
/// [textContrastGuideline] looks text up by its semantics label, so it
/// silently skips text whose node is merged or relabelled.
Finder _enabledText() => find.byElementPredicate((element) {
  if (element.widget is! Text) return false;
  var enabled = true;
  element.visitAncestorElements((ancestor) {
    final enabledHere = switch (ancestor.widget) {
      // WCAG 1.4.3 exempts inactive controls.
      final ButtonStyleButton button => button.enabled,
      final CheckboxListTile tile => tile.enabled ?? tile.onChanged != null,
      _ => true,
    };
    enabled = enabled && enabledHere;
    return enabled;
  });
  return enabled;
}, description: 'enabled Text');

/// Tap targets (44x44 pt for iOS, 48x48 for Android), labels on every tap
/// target, and WCAG AA text contrast. Text of every size must reach 4.5:1,
/// which is stricter than AA asks of large text.
Future<void> expectMeetsGuidelines(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  await expectLater(
    tester,
    meetsGuideline(CustomMinimumContrastGuideline(finder: _enabledText())),
  );
  handle.dispose();
}

/// No text on screen is cut off: not ellipsised, and not squeezed into less
/// height than it needs.
void expectNoClippedText(WidgetTester tester) {
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final text = paragraph.text.toPlainText();
    expect(paragraph.didExceedMaxLines, isFalse, reason: 'cut off: "$text"');
    expect(
      paragraph.size.height + 0.5,
      greaterThanOrEqualTo(
        paragraph.getMaxIntrinsicHeight(paragraph.size.width),
      ),
      reason: 'squeezed: "$text"',
    );
  }
}

/// The page's scrolling part: the first scrollable that scrolls up and
/// down. A sideways one (the intro's cards, D62) is not the page.
final Finder _pageScrollable = find.byWidgetPredicate(
  (w) =>
      w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical,
);

/// Scrolls the page from where it is to its end, checking for clipped text on
/// the way. Overflowing layouts fail the test by themselves. The scrolling
/// part must also keep at least half of the screen: pinned buttons or banners
/// that squeeze it overflow nothing but leave no room to read.
Future<void> expectPageReadable(WidgetTester tester) async {
  expectNoClippedText(tester);
  if (_pageScrollable.evaluate().isEmpty) return;
  final position = tester
      .state<ScrollableState>(_pageScrollable.first)
      .position;
  final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  expect(
    position.viewportDimension,
    greaterThanOrEqualTo(screen / 2),
    reason: 'too little room left for the scrolling page',
  );
  while (position.pixels < position.maxScrollExtent) {
    position.jumpTo((position.pixels + 100).clamp(0, position.maxScrollExtent));
    await tester.pump();
    expectNoClippedText(tester);
  }
  position.jumpTo(0);
  await tester.pumpAndSettle();
}

/// Scrolls down to [finder] and checks it can be tapped, within the screen's
/// width. Returns where to tap: its centre, or, for a widget taller than the
/// screen (a card at three times the text size on a small phone), the centre
/// of the part on screen. A widget no taller than the screen must be tappable
/// at its centre, as before.
Future<Offset> expectReachable(WidgetTester tester, Finder finder) async {
  if (_pageScrollable.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(
      finder,
      100,
      scrollable: _pageScrollable.first,
      // A page at three times the text size on a small phone is very long.
      maxScrolls: 300,
    );
    await tester.pumpAndSettle();
  }
  final rect = tester.getRect(finder);
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(size.width));
  if (rect.height <= size.height) {
    expect(finder.hitTestable(), findsOneWidget);
    return rect.center;
  }
  // Taller than the screen: it scrolls, and a tap on the part that is
  // showing must land on it.
  final shown = rect.intersect(Offset.zero & size);
  expect(shown.isEmpty, isFalse, reason: 'no part of $finder is on screen');
  final hit = HitTestResult();
  tester.binding.hitTestInView(hit, shown.center, tester.view.viewId);
  final target = tester.renderObject(finder);
  expect(
    hit.path.any((entry) => entry.target == target),
    isTrue,
    reason: 'a tap at ${shown.center} does not reach $finder',
  );
  return shown.center;
}

Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
  final point = await expectReachable(tester, finder);
  await tester.tapAt(point);
  await tester.pumpAndSettle();
}

/// The labels a screen reader reads, in swipe order.
List<String> readingOrder(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.label.isNotEmpty)
      node.label
    else if (node.getSemanticsData().tooltip.isNotEmpty)
      node.getSemanticsData().tooltip,
];
