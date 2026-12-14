/// The dose sheet (D52, U2): steppers held at D52's input limits, Reset
/// to the catalogue default, Done with the chosen dose, and Remove for the
/// routine builder (R4).
library;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/features/exercise/dose_sheet.dart';
import 'package:posture_coach/features/exercise/dose_text.dart';

import '../../support/accessibility.dart';

Finder _button(String row, String which) => find.descendant(
  of: find.byKey(ValueKey(row)),
  matching: find.byKey(ValueKey('stepper-$which')),
);

String _value(WidgetTester tester, String row) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ValueKey(row)),
        matching: find.byKey(const ValueKey('stepper-value')),
      ),
    )
    .data!;

bool _enabled(WidgetTester tester, String row, String which) =>
    tester
        .widget<IconButton>(
          find.descendant(
            of: _button(row, which),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed !=
    null;

/// Opens the sheet over a page with no text (the contrast check would
/// otherwise measure a label seen through the scrim) and returns what it
/// gave back, once closed.
Future<Future<DoseSheetResult?>> _open(
  WidgetTester tester, {
  required Dose initial,
  Dose? defaultDose,
  bool followsExercise = false,
  String? removeLabel,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  useScreen(tester, size, textScale: textScale);
  late Future<DoseSheetResult?> result;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: IconButton(
              tooltip: 'open',
              icon: const Icon(Icons.tune),
              onPressed: () => result = showDoseSheet(
                context: context,
                exerciseName: 'Squat',
                initial: initial,
                defaultDose: defaultDose ?? initial,
                followsExercise: followsExercise,
                removeLabel: removeLabel,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byTooltip('open'));
  await tester.pumpAndSettle();
  return result;
}

Future<void> _tapTimes(WidgetTester tester, Finder f, int n) async {
  for (var i = 0; i < n; i++) {
    await tester.tap(f);
    await tester.pump();
  }
}

void main() {
  final reps = Dose(sets: 1, reps: 10, restSeconds: 30);
  final hold = Dose(sets: 1, holdSeconds: 20, restSeconds: 30);

  testWidgets('title, subtitle, Sets, Reps per set and Rest; no Hold, no '
      'Remove by default', (tester) async {
    await _open(tester, initial: reps);
    expect(find.text('Squat dose'), findsOneWidget);
    expect(find.text('Set it to what your plan says'), findsOneWidget);
    expect(find.byKey(const ValueKey('dose_sets')), findsOneWidget);
    expect(find.byKey(const ValueKey('dose_reps')), findsOneWidget);
    expect(find.byKey(const ValueKey('dose_hold')), findsNothing);
    expect(find.byKey(const ValueKey('dose_rest')), findsOneWidget);
    expect(find.byKey(const ValueKey('dose_remove')), findsNothing);
    expect(_value(tester, 'dose_rest'), '30 s');
    expect(find.text('Rest if you add sets'), findsOneWidget);
  });

  testWidgets('sets stop at 1 and 5 (D52)', (tester) async {
    await _open(tester, initial: reps);
    expect(_enabled(tester, 'dose_sets', 'decrease'), isFalse);
    await _tapTimes(tester, _button('dose_sets', 'increase'), 10);
    expect(_value(tester, 'dose_sets'), '${DoseLimits.maxSets}');
    expect(_value(tester, 'dose_sets'), '5');
    expect(_enabled(tester, 'dose_sets', 'increase'), isFalse);
    expect(_enabled(tester, 'dose_sets', 'decrease'), isTrue);
  });

  testWidgets('reps stop at 1 and 30 (D52)', (tester) async {
    await _open(tester, initial: reps);
    await _tapTimes(tester, _button('dose_reps', 'decrease'), 12);
    expect(_value(tester, 'dose_reps'), '1');
    expect(_enabled(tester, 'dose_reps', 'decrease'), isFalse);
    await _tapTimes(tester, _button('dose_reps', 'increase'), 35);
    expect(_value(tester, 'dose_reps'), '30');
    expect(_enabled(tester, 'dose_reps', 'increase'), isFalse);
  });

  testWidgets('a hold shows Hold, not reps, and stops at 5 and 60 s (D52)', (
    tester,
  ) async {
    await _open(tester, initial: hold);
    expect(find.byKey(const ValueKey('dose_reps')), findsNothing);
    await _tapTimes(tester, _button('dose_hold', 'decrease'), 20);
    expect(_value(tester, 'dose_hold'), '5 s');
    expect(_enabled(tester, 'dose_hold', 'decrease'), isFalse);
    await _tapTimes(tester, _button('dose_hold', 'increase'), 60);
    expect(_value(tester, 'dose_hold'), '60 s');
    expect(_enabled(tester, 'dose_hold', 'increase'), isFalse);
  });

  testWidgets('rest moves in 15 s steps and stops at 0 and 180 s (D52)', (
    tester,
  ) async {
    await _open(tester, initial: reps);
    await tester.tap(_button('dose_rest', 'increase'));
    await tester.pump();
    expect(_value(tester, 'dose_rest'), '45 s');
    await _tapTimes(tester, _button('dose_rest', 'decrease'), 5);
    expect(_value(tester, 'dose_rest'), '0 s');
    expect(_enabled(tester, 'dose_rest', 'decrease'), isFalse);
    await _tapTimes(tester, _button('dose_rest', 'increase'), 20);
    expect(_value(tester, 'dose_rest'), '180 s');
    expect(_enabled(tester, 'dose_rest', 'increase'), isFalse);
  });

  testWidgets('Done gives the dose chosen', (tester) async {
    final result = await _open(tester, initial: reps);
    await tester.tap(_button('dose_sets', 'increase'));
    await tester.tap(_button('dose_reps', 'increase'));
    await tester.tap(_button('dose_rest', 'decrease'));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final chosen = await result;
    expect(chosen, isA<DoseChosen>());
    final dose = (chosen! as DoseChosen).dose;
    expect(
      (dose.sets, dose.reps, dose.holdSeconds, dose.restSeconds),
      (2, 11, null, 15),
    );
  });

  testWidgets('Reset goes back to the default without closing', (tester) async {
    final result = await _open(
      tester,
      initial: Dose(sets: 3, reps: 15, restSeconds: 60),
      defaultDose: reps,
    );
    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.byKey(const ValueKey('dose_sheet')), findsOneWidget);
    expect(_value(tester, 'dose_sets'), '1');
    expect(_value(tester, 'dose_reps'), '10');
    expect(_value(tester, 'dose_rest'), '30 s');
    expect(find.text('Rest if you add sets'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(((await result)! as DoseChosen).dose.toJson(), reps.toJson());
  });

  testWidgets('closing it another way changes nothing', (tester) async {
    final result = await _open(tester, initial: reps);
    await tester.tap(_button('dose_sets', 'increase'));
    await tester.pump();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(await result, isNull);
  });

  testWidgets('with a remove label, Remove gives DoseRemoved (R4)', (
    tester,
  ) async {
    final result = await _open(
      tester,
      initial: reps,
      removeLabel: 'Remove from routine',
    );
    await tester.tap(find.text('Remove from routine'));
    await tester.pumpAndSettle();
    expect(await result, isA<DoseRemoved>());
  });

  testWidgets('fits a 390 × 844 phone without scrolling and meets the '
      'guidelines', (tester) async {
    await _open(tester, initial: reps, removeLabel: 'Remove from routine');
    final scroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(DoseSheet),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scroll.position.maxScrollExtent, 0);
    await expectMeetsGuidelines(tester);
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('later step rest is readable and adjustable at $scale', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(
        tester,
        initial: reps.copyWith(sets: 2),
        followsExercise: true,
        size: smallPhone,
        textScale: scale,
      );
      const timing = 'Rest before this exercise and between sets';
      await expectReachable(tester, find.text(timing));
      expect(find.bySemanticsLabel(timing), findsOneWidget);
      await expectPageReadable(tester);
      await expectReachable(tester, _button('dose_rest', 'increase'));
      await expectReachable(tester, find.text('Done'));
      handle.dispose();
    });

    testWidgets('never clips on a small phone at text scale $scale', (
      tester,
    ) async {
      await _open(tester, initial: reps, size: smallPhone, textScale: scale);
      await expectPageReadable(tester);
      for (final f in [
        _button('dose_sets', 'increase'),
        _button('dose_rest', 'increase'),
        find.text('Done'),
      ]) {
        await expectReachable(tester, f);
      }
    });
  }

  group('dose text', () {
    test('zero rest before a later single set is explicit in both forms', () {
      final dose = reps.copyWith(restSeconds: 0);
      expect(
        doseText(dose, perSide: false, withRest: true, followsExercise: true),
        '1 × 10 · no rest',
      );
      expect(
        doseSpokenText(
          dose,
          perSide: false,
          withRest: true,
          followsExercise: true,
        ),
        '1 set of 10 reps, no rest before this exercise',
      );
    });
    test('short form, per side and rest', () {
      expect(doseText(reps, perSide: false), '1 × 10');
      expect(doseText(reps, perSide: true), '1 × 10 each side');
      expect(doseText(reps, perSide: false, withRest: true), '1 × 10');
      expect(doseText(hold, perSide: false), '1 × 20 s hold');
      expect(
        doseText(
          Dose(sets: 2, reps: 8, restSeconds: 0),
          perSide: false,
          withRest: true,
        ),
        '2 × 8 · no rest',
      );
    });

    test('spoken form, in words', () {
      expect(
        doseSpokenText(reps, perSide: true, withRest: true),
        '1 set of 10 reps on each side',
      );
      expect(
        doseSpokenText(
          Dose(sets: 3, holdSeconds: 20, restSeconds: 0),
          perSide: false,
          withRest: true,
        ),
        '3 sets, hold for 20 seconds, no rest between sets',
      );
    });
  });
}
