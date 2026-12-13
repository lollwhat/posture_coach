/// U1's shared widgets (D54): states, limits, semantics and sizes, without
/// golden images. Large text on a small phone and the accessibility
/// guidelines for each (NF-8).
library;

import 'dart:ui' show SemanticsFlags, Tristate;

import 'package:coach_core/coach_core.dart' show RepMarker;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/theme/tokens.dart';
import 'package:posture_coach/app/widgets/app_sheet.dart';
import 'package:posture_coach/app/widgets/buttons.dart';
import 'package:posture_coach/app/widgets/choice_group.dart' show Choice;
import 'package:posture_coach/app/widgets/floating_tab_bar.dart';
import 'package:posture_coach/app/widgets/list_row.dart';
import 'package:posture_coach/app/widgets/rep_row.dart';
import 'package:posture_coach/app/widgets/segmented_toggle.dart';
import 'package:posture_coach/app/widgets/value_stepper.dart';

import '../../support/accessibility.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
  Size size = tallScreen,
}) async {
  useScreen(tester, size, textScale: textScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(Spacing.screen),
            children: [child],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Color? _fill(WidgetTester tester, Finder button) => tester
    .widget<ButtonStyleButton>(button)
    .style
    ?.backgroundColor
    ?.resolve({});

SemanticsNode _node(WidgetTester tester, Finder f) => tester.getSemantics(f);

SemanticsFlags _flags(SemanticsNode n) => n.getSemanticsData().flagsCollection;

bool _selected(SemanticsNode n) => _flags(n).isSelected == Tristate.isTrue;

/// Large text on the smallest phone: no overflow (the framework fails the
/// test on one), no clipped text, and the guidelines.
Future<void> _expectLargeTextOk(WidgetTester tester, Widget child) async {
  for (final scale in [2.0, 3.0]) {
    await _pump(tester, child, textScale: scale, size: smallPhone);
    expectNoClippedText(tester);
    await expectMeetsGuidelines(tester);
  }
}

void main() {
  group('buttons', () {
    testWidgets('the main button is black, 52 pt tall and full width', (
      tester,
    ) async {
      await _pump(
        tester,
        PrimaryButton(label: 'Start', icon: Icons.play_arrow, onPressed: () {}),
      );
      final button = find.byType(FilledButton);
      expect(_fill(tester, button), D54.action);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(52));
      expect(
        tester.getSize(button).width,
        tallScreen.width - 2 * Spacing.screen,
      );
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
    });

    testWidgets('the secondary button is grey with ink text', (tester) async {
      await _pump(tester, SecondaryButton(label: 'Skip', onPressed: () {}));
      final button = find.byType(FilledButton);
      expect(_fill(tester, button), D54.row);
      expect(
        tester.widget<FilledButton>(button).style?.foregroundColor?.resolve({}),
        D54.ink,
      );
    });

    testWidgets('the outlined button has a 3:1 control border', (tester) async {
      await _pump(
        tester,
        SecondaryButton(
          label: 'End routine',
          outlined: true,
          compact: true,
          expand: false,
          onPressed: () {},
        ),
      );
      final button = find.byType(OutlinedButton);
      final theme = buildAppTheme().outlinedButtonTheme.style!;
      expect(theme.side?.resolve({})?.color, D54.controlLine);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    });

    testWidgets('buttons survive large text', (tester) async {
      await _expectLargeTextOk(
        tester,
        Column(
          children: [
            PrimaryButton(label: 'Start now', onPressed: () {}),
            SecondaryButton(label: 'Skip squat', onPressed: () {}),
            SecondaryButton(
              label: 'End routine',
              outlined: true,
              onPressed: () {},
            ),
          ],
        ),
      );
    });
  });

  group('FigureListRow', () {
    Widget row({VoidCallback? onTap}) => FigureListRow(
      title: 'Wall slide',
      subtitle: '2 × 12 · Front view',
      detail: 'Last time: Tue, 12 reps',
      figure: const SizedBox.square(dimension: 40),
      onTap: onTap,
    );

    testWidgets('is one grey button read as name, dose and last time', (
      tester,
    ) async {
      var taps = 0;
      await _pump(tester, row(onTap: () => taps++));
      final node = _node(tester, find.byType(FigureListRow));
      expect(_flags(node).isButton, isTrue);
      expect(
        node.getSemanticsData().label,
        'Wall slide\n2 × 12 · Front view\nLast time: Tue, 12 reps',
      );
      await tester.tap(find.byType(FigureListRow));
      expect(taps, 1);
      final material = tester.widget<Material>(
        find.descendant(
          of: find.byType(FigureListRow),
          matching: find.byType(Material),
        ),
      );
      expect(material.color, D54.row);
    });

    testWidgets('the figure tile is 56 pt and the row at least 64', (
      tester,
    ) async {
      await _pump(tester, row(onTap: () {}));
      expect(
        tester.getSize(find.byKey(const ValueKey('figure-tile'))),
        const Size.square(FigureListRow.figureTileSize),
      );
      expect(
        tester.getSize(find.byType(FigureListRow)).height,
        greaterThanOrEqualTo(64),
      );
      expect(find.byType(ChevronCircle), findsOneWidget);
    });

    testWidgets('small lines are secondary, not muted, on the grey row', (
      tester,
    ) async {
      await _pump(tester, row(onTap: () {}));
      for (final s in ['2 × 12 · Front view', 'Last time: Tue, 12 reps']) {
        expect(tester.widget<Text>(find.text(s)).style?.color, D54.secondary);
      }
      final title = tester.widget<Text>(find.text('Wall slide'));
      expect(title.style?.fontFamily, Fonts.manrope);
    });

    testWidgets('survives large text', (tester) async {
      await _expectLargeTextOk(tester, row(onTap: () {}));
    });
  });

  group('SegmentedToggle', () {
    Widget toggle(String selected, ValueChanged<String> onSelected) =>
        SegmentedToggle(
          semanticsLabel: 'Show',
          segments: const [
            Choice('routines', 'Routines'),
            Choice('exercises', 'Exercises'),
          ],
          selected: selected,
          onSelected: onSelected,
        );

    testWidgets('the selected segment has a tick and a heavier label', (
      tester,
    ) async {
      await _pump(tester, toggle('routines', (_) {}));
      expect(find.byIcon(Icons.check), findsOneWidget);
      final on = tester.widget<Text>(find.text('Routines'));
      final off = tester.widget<Text>(find.text('Exercises'));
      expect(on.style?.fontWeight, FontWeight.w500);
      expect(off.style?.fontWeight, FontWeight.w400);
      expect(on.style?.color, D54.ink);
      expect(off.style?.color, D54.secondary);
      // The tick sits in the selected segment.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('segment-Routines')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
    });

    testWidgets('segments are selected buttons in a group', (tester) async {
      await _pump(tester, toggle('exercises', (_) {}));
      final on = _node(tester, find.byKey(const ValueKey('segment-Exercises')));
      final off = _node(tester, find.byKey(const ValueKey('segment-Routines')));
      for (final n in [on, off]) {
        expect(_flags(n).isButton, isTrue);
        expect(_flags(n).isInMutuallyExclusiveGroup, isTrue);
      }
      expect(_selected(on), isTrue);
      expect(_selected(off), isFalse);
    });

    testWidgets('tapping a segment selects it; the track is 48 pt', (
      tester,
    ) async {
      String? picked;
      await _pump(tester, toggle('routines', (v) => picked = v));
      await tester.tap(find.text('Exercises'));
      expect(picked, 'exercises');
      expect(
        tester.getSize(find.byType(SegmentedToggle<String>)).height,
        greaterThanOrEqualTo(Sizes.minTapTarget),
      );
      // Each segment's own tap area meets the targets, not only the track.
      await expectMeetsGuidelines(tester);
    });

    testWidgets('survives large text', (tester) async {
      await _expectLargeTextOk(tester, toggle('routines', (_) {}));
    });
  });

  group('ValueStepper', () {
    Widget stepper(
      int value,
      ValueChanged<int> onChanged, {
      int min = 1,
      int max = 5,
      int step = 1,
    }) => ValueStepper(
      label: 'Sets',
      value: value,
      min: min,
      max: max,
      step: step,
      format: (v) => '$v',
      decreaseLabel: 'Fewer sets',
      increaseLabel: 'More sets',
      onChanged: onChanged,
    );

    IconButton button(WidgetTester tester, String key) => tester.widget(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(IconButton),
      ),
    );

    testWidgets('steps up and down by its step', (tester) async {
      final seen = <int>[];
      await _pump(tester, stepper(45, seen.add, min: 0, max: 180, step: 15));
      await tester.tap(find.byKey(const ValueKey('stepper-increase')));
      await tester.tap(find.byKey(const ValueKey('stepper-decrease')));
      expect(seen, [60, 30]);
    });

    testWidgets('at the top limit, + is disabled and greyed', (tester) async {
      await _pump(tester, stepper(5, (_) {}));
      expect(button(tester, 'stepper-increase').onPressed, isNull);
      expect(button(tester, 'stepper-decrease').onPressed, isNotNull);
      expect(
        button(tester, 'stepper-increase').style?.side?.resolve({})?.color,
        D54.line,
      );
    });

    testWidgets('at the bottom limit, − is disabled', (tester) async {
      await _pump(tester, stepper(1, (_) {}));
      expect(button(tester, 'stepper-decrease').onPressed, isNull);
      expect(button(tester, 'stepper-increase').onPressed, isNotNull);
    });

    testWidgets('never steps past a limit that is not a whole step away', (
      tester,
    ) async {
      final seen = <int>[];
      await _pump(tester, stepper(170, seen.add, min: 0, max: 180, step: 15));
      await tester.tap(find.byKey(const ValueKey('stepper-increase')));
      expect(seen, [180]);
    });

    testWidgets('reads as one adjustable value with labelled buttons', (
      tester,
    ) async {
      final seen = <int>[];
      await _pump(tester, stepper(2, seen.add));
      final data = _node(tester, find.byType(ValueStepper)).getSemanticsData();
      expect(data.label, 'Sets');
      expect(data.value, '2');
      expect(data.increasedValue, '3');
      expect(data.decreasedValue, '1');
      expect(find.byTooltip('Fewer sets'), findsOneWidget);
      expect(find.byTooltip('More sets'), findsOneWidget);
      final handle = tester.ensureSemantics();
      tester.semantics.performAction(
        find.semantics.byLabel('Sets'),
        SemanticsAction.increase,
      );
      handle.dispose();
      expect(seen, [3]);
    });

    testWidgets('buttons are 44 pt circles with a 48 pt target', (
      tester,
    ) async {
      await _pump(tester, stepper(2, (_) {}));
      final b = find.byKey(const ValueKey('stepper-increase'));
      expect(tester.getSize(b).width, greaterThanOrEqualTo(48));
      expect(
        button(tester, 'stepper-increase').style?.fixedSize?.resolve({}),
        const Size(44, 44),
      );
    });

    testWidgets('survives large text', (tester) async {
      await _expectLargeTextOk(tester, stepper(2, (_) {}));
    });
  });

  group('AppSheet', () {
    Future<void> open(
      WidgetTester tester, {
      double textScale = 1,
      Size size = const Size(390, 844),
      VoidCallback? onReset,
      VoidCallback? onDone,
    }) async {
      useScreen(tester, size, textScale: textScale);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                // An icon, not text: the guidelines would check a label
                // left under the scrim.
                child: IconButton(
                  tooltip: 'open',
                  icon: const Icon(Icons.tune),
                  onPressed: () => showAppSheet<void>(
                    context: context,
                    builder: (_) => AppSheet(
                      title: 'Squat dose',
                      subtitle: 'Set it to what your plan says',
                      actionLabel: 'Reset',
                      onAction: onReset,
                      primaryLabel: 'Done',
                      onPrimary: onDone,
                      child: DividedRows(
                        children: [
                          for (final l in ['Sets', 'Reps per set', 'Rest'])
                            ValueStepper(
                              label: l,
                              value: 2,
                              min: 1,
                              max: 5,
                              decreaseLabel: 'Less $l',
                              increaseLabel: 'More $l',
                              onChanged: (_) {},
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('has a handle, a serif header title, Reset and Done', (
      tester,
    ) async {
      var resets = 0, dones = 0;
      await open(tester, onReset: () => resets++, onDone: () => dones++);
      expect(find.byKey(const ValueKey('sheet-handle')), findsOneWidget);
      final title = tester.widget<Text>(find.text('Squat dose'));
      expect(title.style?.fontFamily, Fonts.manrope);
      final node = _node(tester, find.text('Squat dose'));
      expect(_flags(node).isHeader, isTrue);
      await tester.tap(find.text('Reset'));
      await tester.tap(find.text('Done'));
      expect((resets, dones), (1, 1));
      expect(find.byType(Divider), findsNWidgets(2));
    });

    testWidgets('fits a 390 × 844 phone without scrolling', (tester) async {
      await open(tester);
      final scroll = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(AppSheet),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scroll.position.maxScrollExtent, 0);
      await expectMeetsGuidelines(tester);
    });

    // Give each scale its own navigator. On a small screen the sheet
    // can cover the scrim, so tapping the top corner may not dismiss it.
    for (final scale in [2.0, 3.0]) {
      testWidgets('scrolls to Done without clipping at ${scale}x text', (
        tester,
      ) async {
        var dones = 0;
        await open(
          tester,
          textScale: scale,
          size: smallPhone,
          onDone: () => dones++,
        );
        expectNoClippedText(tester);
        await scrollAndTap(tester, find.text('Done'));
        expect(dones, 1);
      });
    }
  });

  group('rep row and bar', () {
    testWidgets('a rep without a cue is a blue pill with a white number', (
      tester,
    ) async {
      await _pump(
        tester,
        RepMarkerPill(marker: const RepMarker(number: 3, cued: false)),
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(RepMarkerPill),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect((box.decoration as ShapeDecoration).color, D54.accent);
      expect(tester.widget<Text>(find.text('3')).style?.color, D54.onAccent);
    });

    testWidgets('a rep with a cue is a dashed amber outline', (tester) async {
      await _pump(
        tester,
        RepMarkerPill(marker: const RepMarker(number: 6, cued: true)),
      );
      expect(
        find.descendant(
          of: find.byType(RepMarkerPill),
          matching: find.byType(DecoratedBox),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(RepMarkerPill),
          matching: find.byType(CustomPaint),
        ),
        paints..path(color: D54.cueMarkerLine, style: PaintingStyle.stroke),
      );
      expect(
        tester.widget<Text>(find.text('6')).style?.color,
        D54.cueMarkerText,
      );
    });

    testWidgets('the bar splits by share, solid then dashed', (tester) async {
      await _pump(
        tester,
        const Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 96, child: RepBar(withoutCue: 3, withCue: 1)),
        ),
      );
      final solid = tester.getSize(
        find.byKey(const ValueKey('rep-bar-without-cue')),
      );
      final dashed = tester.getSize(
        find.byKey(const ValueKey('rep-bar-with-cue')),
      );
      // 96 minus the 2 pt gap, shared 3 to 1.
      expect(solid.width, closeTo(70.5, 0.01));
      expect(dashed.width, closeTo(23.5, 0.01));
      // Both parts are the bar's full height.
      expect((solid.height, dashed.height), (6, 6));
      expect(
        find.byKey(const ValueKey('rep-bar-with-cue')),
        paints..path(color: D54.cueMarkerLine, style: PaintingStyle.stroke),
      );
      expect(
        _node(tester, find.byType(RepBar)).getSemanticsData().label,
        '3 reps without a form cue, 1 with one',
      );
    });

    testWidgets('a bar with no cued reps has no dashed part', (tester) async {
      await _pump(
        tester,
        const Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 88, child: RepBar(withoutCue: 20, withCue: 0)),
        ),
      );
      expect(find.byKey(const ValueKey('rep-bar-with-cue')), findsNothing);
      expect(
        tester.getSize(find.byKey(const ValueKey('rep-bar-without-cue'))).width,
        88,
      );
    });

    test('bar wording counts and never grades', () {
      expect(
        repBarSemantics(withoutCue: 20, withCue: 0),
        '20 reps without a form cue',
      );
      expect(
        repBarSemantics(withoutCue: 0, withCue: 1),
        '1 rep with a form cue',
      );
      expect(repBarSemantics(withoutCue: 0, withCue: 0), 'No reps');
      expect(
        repBarSemantics(withoutCue: 1, withCue: 2),
        '1 rep without a form cue, 2 with one',
      );
    });
  });

  group('FloatingTabBar', () {
    const tabs = [
      FloatingTab(icon: Icons.home_outlined, label: 'Home'),
      FloatingTab(icon: Icons.list, label: 'Exercises'),
      FloatingTab(icon: Icons.history, label: 'History'),
    ];

    Widget bar(int current, ValueChanged<int> onSelected) => FloatingTabBar(
      tabs: tabs,
      currentIndex: current,
      onSelected: onSelected,
    );

    testWidgets('the selected tab is a blue pill with a heavier white label', (
      tester,
    ) async {
      await _pump(tester, bar(1, (_) {}));
      final on = tester.widget<Text>(find.text('Exercises'));
      final off = tester.widget<Text>(find.text('Home'));
      expect(on.style?.color, D54.onAccent);
      expect(on.style?.fontWeight, FontWeight.w600);
      expect(off.style?.color, D54.onTabBar);
      expect(off.style?.fontWeight, FontWeight.w400);
      final pill = tester.widget<Ink>(
        find.descendant(
          of: find.byKey(const ValueKey('tab-Exercises')),
          matching: find.byType(Ink),
        ),
      );
      expect((pill.decoration! as ShapeDecoration).color, D54.accent);
      final other = tester.widget<Ink>(
        find.descendant(
          of: find.byKey(const ValueKey('tab-Home')),
          matching: find.byType(Ink),
        ),
      );
      expect((other.decoration! as ShapeDecoration).color, isNull);
    });

    testWidgets('tabs are announced selected or not, and tap through', (
      tester,
    ) async {
      final picked = <int>[];
      await _pump(tester, bar(0, picked.add));
      final home = _node(tester, find.byKey(const ValueKey('tab-Home')));
      final history = _node(tester, find.byKey(const ValueKey('tab-History')));
      expect(home.getSemanticsData().label, 'Home');
      expect(_selected(home), isTrue);
      expect(_selected(history), isFalse);
      expect(_flags(history).isButton, isTrue);
      await tester.tap(find.text('History'));
      expect(picked, [2]);
    });

    testWidgets('the bar is 64 pt, inset 24 from the sides', (tester) async {
      await _pump(tester, bar(0, (_) {}));
      final container = find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.byType(Container),
      );
      final rect = tester.getRect(container.first);
      expect(rect.height, greaterThanOrEqualTo(Sizes.tabBarHeight));
      expect(
        rect.width,
        tallScreen.width - 2 * Spacing.screen - 2 * Sizes.tabBarInset,
      );
      await expectMeetsGuidelines(tester);
    });

    testWidgets('grows with large text instead of clipping', (tester) async {
      await _expectLargeTextOk(tester, bar(0, (_) {}));
    });
  });
}
