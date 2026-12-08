/// Manrope is one variable font (D56): the weight a style asks for is drawn
/// only if its weight axis says the same. A bare `copyWith(fontWeight: …)`
/// keeps the old axis value, so a selected tab or chip would not get
/// heavier (fyp-reviewer, U2). These tests walk the text on screen and check
/// that every weight is also on the axis.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/widgets/widget_gallery.dart';

import '../../support/accessibility.dart';
import '../../support/test_content.dart';

/// Every text run on screen whose weight differs from its weight axis.
List<String> _mismatches(WidgetTester tester) {
  final out = <String>[];
  void visit(InlineSpan span, TextStyle? inherited) {
    final style = inherited?.merge(span.style) ?? span.style;
    if (span is TextSpan) {
      final weight = style?.fontWeight;
      if (weight != null && (span.text ?? '').trim().isNotEmpty) {
        final axis = style?.fontVariations
            ?.where((v) => v.axis == 'wght')
            .map((v) => v.value)
            .firstOrNull;
        if (axis != weight.value.toDouble()) {
          out.add('"${span.text}": fontWeight ${weight.value}, wght $axis');
        }
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        visit(child, style);
      }
    }
  }

  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    visit(rich.text, null);
  }
  return out;
}

void main() {
  testWidgets('the widget gallery draws every weight on the axis', (
    tester,
  ) async {
    useScreen(tester, tallScreen);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: WidgetGalleryScreen(
          loadAsset: (path) async => File(path).readAsStringSync(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RichText), findsWidgets);
    expect(_mismatches(tester), isEmpty);
  });

  testWidgets('the selected tab and filter chip are heavier on the axis too '
      '(D55)', (tester) async {
    useScreen(tester, const Size(390, 844));
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Exercises')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter_hips_legs')));
    await tester.pumpAndSettle();
    expect(_mismatches(tester), isEmpty);
  });
}
