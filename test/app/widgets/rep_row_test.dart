import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/widgets/rep_row.dart';

import '../../support/accessibility.dart';

RepResult _rep(int n, [List<String> flags = const []]) => RepResult(
  number: n,
  completedAt: Duration(seconds: n),
  flaggedRules: flags,
);

Future<void> _pump(WidgetTester tester, RepRow row) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(body: RepRowView(row: row)),
  ),
);

/// The rep row (D44, visual design spec section 6): cued reps differ from
/// the others in shape, not only colour (principle 2).
void main() {
  final row = RepRow.of([
    _rep(1),
    _rep(2, ['uneven_elbow_height']),
    _rep(3),
  ], (_) => 'Elbows uneven');

  Finder inMarker(int n, Finder matching) => find.descendant(
    of: find.byKey(ValueKey('rep-marker-$n')),
    matching: matching,
  );

  /// The marker's fill, or null when it has none.
  Color? fillOf(WidgetTester tester, int n) {
    for (final box in tester.widgetList<DecoratedBox>(
      inMarker(n, find.byType(DecoratedBox)),
    )) {
      if (box.decoration case ShapeDecoration(:final color?)) return color;
      if (box.decoration case BoxDecoration(:final color?)) return color;
    }
    return null;
  }

  bool outlined(WidgetTester tester, int n) => tester
      .widgetList<CustomPaint>(inMarker(n, find.byType(CustomPaint)))
      .any((p) => p.painter != null);

  testWidgets('a cued rep is an unfilled outline; a rep without a cue is '
      'filled with no outline', (tester) async {
    await _pump(tester, row);
    expect(fillOf(tester, 2), isNull);
    expect(outlined(tester, 2), isTrue);
    for (final n in [1, 3]) {
      expect(fillOf(tester, n), isNotNull, reason: 'rep $n');
      expect(outlined(tester, n), isFalse, reason: 'rep $n');
    }
  });

  testWidgets('every marker shows its rep number', (tester) async {
    await _pump(tester, row);
    for (final n in [1, 2, 3]) {
      expect(inMarker(n, find.text('$n')), findsOneWidget);
    }
  });

  testWidgets('one text alternative for the whole row', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, row);
    expect(find.bySemanticsLabel('3 reps. Form cue on rep 2.'), findsOneWidget);
    expect(find.bySemanticsLabel('2'), findsNothing);
    handle.dispose();
  });

  test('wording counts reps and never grades them', () {
    expect(repRowTotalText(row), '2 of 3 reps without a form cue');
    expect(cuedRepsText(row.cued.single), '2: Elbows uneven');
    expect(
      repRowSemantics(RepRow.of([_rep(1)], (_) => '')),
      '1 rep. No form cues.',
    );
    expect(joinNumbers([1, 6, 7]), '1, 6 and 7');
  });

  testWidgets('contrast and labels (NF-8)', (tester) async {
    useScreen(tester, tallScreen);
    await _pump(tester, row);
    await expectMeetsGuidelines(tester);
  });
}
