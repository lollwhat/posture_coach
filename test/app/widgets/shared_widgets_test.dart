/// Shared widgets (visual design spec section 4, V1): labels, tap targets,
/// contrast and large text (NF-8), and the visual rules (principles 2, 5).
library;

import 'dart:ui' show SemanticsFlags, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/theme/tokens.dart';
import 'package:posture_coach/app/widgets/app_dialog.dart';
import 'package:posture_coach/app/widgets/buttons.dart';
import 'package:posture_coach/app/widgets/cards.dart';
import 'package:posture_coach/app/widgets/choice_group.dart';
import 'package:posture_coach/app/widgets/info_chip.dart';
import 'package:posture_coach/app/widgets/safety_note.dart';
import 'package:posture_coach/app/widgets/states.dart';

import '../../support/accessibility.dart';

Future<void> pumpThemed(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
  Size size = tallScreen,
  bool scroll = true,
  bool settle = true,
}) async {
  useScreen(tester, size, textScale: textScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: SafeArea(
          child: scroll
              ? ListView(
                  padding: const EdgeInsets.all(Spacing.screen),
                  children: [child],
                )
              : child,
        ),
      ),
    ),
  );
  // A spinner never settles.
  settle ? await tester.pumpAndSettle() : await tester.pump();
}

/// Every widget at once, as a screen would show them.
Widget gallery({ValueChanged<String>? onChoice, String? selected}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    PrimaryButton(label: 'Start', onPressed: () {}),
    const SizedBox(height: 12),
    SecondaryButton(label: 'Do 2 sets', onPressed: () {}),
    const SizedBox(height: 12),
    SecondaryButton(
      label: 'Delete all my data',
      onPressed: () {},
      outlined: true,
    ),
    const SizedBox(height: 12),
    ChoiceGroup<String>(
      choices: const [
        Choice('easy', 'Too easy'),
        Choice('right', 'About right'),
        Choice('hard', 'Too hard'),
      ],
      selected: selected ?? 'right',
      onSelected: onChoice ?? (_) {},
    ),
    const SizedBox(height: 12),
    BodyPartCard(
      title: 'Hips and legs',
      subtitle: '1 exercise',
      icon: Icons.directions_walk,
      initiallyExpanded: true,
      children: [
        ExerciseCard(
          name: 'Split squat',
          dosage: '10 reps each leg',
          cameraView: 'Side view',
          onTap: () {},
        ),
      ],
    ),
    const SizedBox(height: 12),
    SetOfferCard(
      message: 'Last time felt about right. Do 2 sets this time?',
      keepLabel: 'Keep 1 set',
      onKeep: () {},
      acceptLabel: 'Do 2 sets',
      onAccept: () {},
    ),
    const SizedBox(height: 12),
    const InfoChip(label: 'Side view'),
    const SizedBox(height: 12),
    InfoChip(label: 'Skeleton only', onTap: () {}),
    const SizedBox(height: 12),
    const SafetyNote(
      title: 'If it hurts, stop',
      text:
          'If an exercise caused pain, stop doing it and speak to a health '
          'professional.',
    ),
    const SizedBox(height: 12),
    const SizedBox(
      height: 320,
      child: EmptyState(
        title: 'No sessions yet',
        message: 'Your sets show here.',
      ),
    ),
    SizedBox(
      height: 360,
      child: ErrorState(
        title: 'Could not load your history',
        message: 'Your data is still on this phone.',
        onRetry: () {},
      ),
    ),
  ],
);

void main() {
  group('accessibility (NF-8)', () {
    testWidgets('all widgets meet tap target, label and contrast guidelines', (
      tester,
    ) async {
      await pumpThemed(tester, gallery());
      await expectMeetsGuidelines(tester);
    });

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('readable on a small phone at text scale $scale', (
        tester,
      ) async {
        await pumpThemed(tester, gallery(), textScale: scale, size: smallPhone);
        await expectPageReadable(tester);
        await expectMeetsGuidelines(tester);
      });
    }

    testWidgets('the primary button is 56 pt tall and full width', (
      tester,
    ) async {
      await pumpThemed(tester, PrimaryButton(label: 'Start', onPressed: () {}));
      final size = tester.getSize(find.byType(FilledButton));
      expect(size.height, greaterThanOrEqualTo(Sizes.primaryButtonHeight));
      expect(size.width, tallScreen.width - 2 * Spacing.screen);
    });

    testWidgets('a tappable chip is 44 pt tall', (tester) async {
      await pumpThemed(tester, InfoChip(label: 'Skeleton only', onTap: () {}));
      expect(
        tester.getSize(find.byType(InkWell)).height,
        greaterThanOrEqualTo(Sizes.minTapTarget),
      );
    });
  });

  group('ChoiceGroup', () {
    testWidgets('announces the selected choice as selected', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpThemed(tester, gallery());
      expect(
        tester.getSemantics(find.text('About right')),
        matchesSemantics(
          label: 'About right',
          isSelected: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          isButton: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester
            .getSemantics(find.text('Too easy'))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        isNot(Tristate.isTrue),
      );
      handle.dispose();
    });

    testWidgets('selection is shown by a tick, not fill alone '
        '(principle 2)', (tester) async {
      await pumpThemed(tester, gallery());
      Finder pill(String label) =>
          find.ancestor(of: find.text(label), matching: find.byType(Ink));
      expect(
        find.descendant(
          of: pill('About right'),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      for (final other in ['Too easy', 'Too hard']) {
        expect(
          find.descendant(of: pill(other), matching: find.byIcon(Icons.check)),
          findsNothing,
        );
      }
    });

    testWidgets('tapping a choice reports its value', (tester) async {
      String? picked;
      await pumpThemed(tester, gallery(onChoice: (v) => picked = v));
      await tester.tap(find.text('Too hard'));
      expect(picked, 'hard');
    });

    testWidgets('stacks the choices with large text', (tester) async {
      await pumpThemed(tester, gallery(), textScale: 2, size: smallPhone);
      final a = tester.getRect(find.text('Too easy'));
      final b = tester.getRect(find.text('About right'));
      expect(b.top, greaterThan(a.bottom));
    });
  });

  group('BodyPartCard', () {
    testWidgets('the header is one button announced as expanded or '
        'collapsed, and toggles its exercise cards', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpThemed(
        tester,
        BodyPartCard(
          title: 'Shoulders and upper back',
          subtitle: '1 exercise',
          icon: Icons.accessibility_new,
          children: [
            ExerciseCard(
              name: 'Wall slide',
              dosage: '10 reps',
              cameraView: 'Front view',
              onTap: () {},
            ),
          ],
        ),
      );
      final header = find.byKey(const ValueKey('body-part-header'));
      SemanticsFlags flags() =>
          tester.getSemantics(header).getSemanticsData().flagsCollection;
      expect(flags().isButton, isTrue);
      expect(flags().isExpanded, Tristate.isFalse);
      expect(find.text('Wall slide'), findsNothing);

      await tester.tap(header);
      await tester.pumpAndSettle();
      expect(flags().isExpanded, Tristate.isTrue);
      expect(find.text('Wall slide'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('no animation when reduce-motion is on', (tester) async {
      useScreen(tester, tallScreen);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: BodyPartCard(
                title: 'Hips and legs',
                subtitle: '1 exercise',
                icon: Icons.directions_walk,
                children: const [Text('child')],
              ),
            ),
          ),
        ),
      );
      final animated = tester.widget<AnimatedSize>(find.byType(AnimatedSize));
      expect(animated.duration, Duration.zero);
    });
  });

  group('ExerciseCard', () {
    testWidgets('the whole card is one link with name, dosage and view', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await pumpThemed(
        tester,
        ExerciseCard(
          name: 'Split squat',
          dosage: '10 reps each leg',
          cameraView: 'Side view',
          onTap: () => taps++,
        ),
      );
      expect(
        find.bySemanticsLabel('Split squat. 10 reps each leg. Side view.'),
        findsOneWidget,
      );
      final node = tester.getSemantics(
        find.bySemanticsLabel('Split squat. 10 reps each leg. Side view.'),
      );
      expect(node.getSemanticsData().flagsCollection.isLink, isTrue);
      // A screen reader can activate it (TalkBack needs the action).
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(find.bySemanticsLabel('Side view'), findsNothing);
      await tester.tap(find.text('Split squat'));
      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('the Last time line is shown under the chips, in the muted '
        'text colour, and is the last part of the spoken label (HO-1)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpThemed(
        tester,
        ExerciseCard(
          name: 'Split squat',
          dosage: '10 reps each leg',
          cameraView: 'Side view',
          lastTime: 'Last time: 6 Dec \u00b7 9 of 10 reps without a form cue',
          lastTimeSpoken: 'Last time: 6 Dec, 9 of 10 reps without a form cue',
          onTap: () {},
        ),
      );
      final line = find.text(
        'Last time: 6 Dec \u00b7 9 of 10 reps without a form cue',
      );
      expect(line, findsOneWidget);
      expect(
        tester.getTopLeft(line).dy,
        greaterThan(tester.getBottomLeft(find.text('Side view')).dy),
      );
      expect(
        tester.widget<Text>(line).style?.color,
        buildAppTheme().textTheme.bodySmall?.color,
      );
      expect(
        find.bySemanticsLabel(
          'Split squat. 10 reps each leg. Side view. '
          'Last time: 6 Dec, 9 of 10 reps without a form cue.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('without a Last time line the card is as before', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        ExerciseCard(
          name: 'Split squat',
          dosage: '10 reps each leg',
          cameraView: 'Side view',
          onTap: () {},
        ),
      );
      expect(find.textContaining('Last time'), findsNothing);
    });
  });

  group('SafetyNote (principle 5)', () {
    testWidgets('full-contrast text with nothing to collapse or dismiss', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const SafetyNote(text: 'Stop if an exercise causes pain.'),
      );
      final text = tester.widget<Text>(
        find.text('Stop if an exercise causes pain.'),
      );
      expect(text.style?.color, buildAppTheme().colorScheme.onSurface);
      expect(find.byType(InkWell), findsNothing);
      expect(find.byType(GestureDetector), findsNothing);
      expect(find.byType(ExpansionTile), findsNothing);
    });
  });

  group('states', () {
    testWidgets('the error state uses an icon and the error role', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const ErrorState(message: 'Could not save this session.'),
        scroll: false,
      );
      final icon = tester.widget<Icon>(find.byIcon(Icons.error_outline));
      expect(icon.color, buildAppTheme().colorScheme.error);
      expect(find.text('Could not save this session.'), findsOneWidget);
    });

    testWidgets('the loading state has a label for screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpThemed(
        tester,
        const LoadingState(label: 'Loading history'),
        scroll: false,
        settle: false,
      );
      expect(find.bySemanticsLabel('Loading history'), findsOneWidget);
      handle.dispose();
    });
  });

  group('AppDialog', () {
    Future<bool?> open(WidgetTester tester) async {
      bool? result;
      useScreen(tester, smallPhone);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async => result = await showAppDialog(
                    context,
                    title: 'Delete all your data?',
                    message:
                        'History and settings are removed from this '
                        'phone. This cannot be undone.',
                    confirmLabel: 'Delete all my data',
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
      return result;
    }

    testWidgets('names the destructive action and meets guidelines', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Delete all my data'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('OK'), findsNothing);
      await expectMeetsGuidelines(tester);
    });

    testWidgets('confirm resolves true, cancel false', (tester) async {
      bool? result;
      useScreen(tester, smallPhone);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async => result = await showAppDialog(
                    context,
                    title: 'Leave coaching?',
                    message: 'This set is not saved.',
                    confirmLabel: 'Leave coaching',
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
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isFalse);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave coaching'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });

    testWidgets('readable at text scale 3 on a small phone', (tester) async {
      await open(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      await tester.pumpAndSettle();
      expectNoClippedText(tester);
    });
  });
}
