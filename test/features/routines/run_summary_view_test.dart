import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/theme/tokens.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/routines/run_controller.dart';
import 'package:posture_coach/features/routines/run_summary_view.dart';

import '../../support/accessibility.dart';
import '../../support/test_content.dart';

final _date = DateTime(2026, 12, 12);
late RoutineRunRequest _request;

ExerciseEntry _entry(
  String id,
  List<String> flags, {
  bool skippedRight = false,
}) {
  final split = id == 'split_squat';
  final name = split ? 'Split squat' : 'Wall slide';
  return ExerciseEntry(
    exerciseId: id,
    exerciseName: name,
    startedAt: _date,
    sets: [
      CompletedSet(
        exerciseId: id,
        exerciseName: name,
        startedAt: _date,
        finishedAt: _date,
        isHold: false,
        held: Duration.zero,
        coachedSide: split ? Side.left : null,
        selfReported: split
            ? SelfReportedSide(side: Side.right, done: !skippedRight)
            : null,
        reps: [
          for (var i = 1; i <= 2; i++)
            RepResult(
              number: i,
              completedAt: Duration(seconds: i),
              flaggedRules: flags,
            ),
        ],
      ),
    ],
  );
}

Widget _page({
  List<String> flags = const ['uneven_elbow_height'],
  StepResult last = StepResult.done,
  bool failed = false,
}) => MaterialApp(
  theme: buildAppTheme(),
  home: RoutineSummaryView(
    request: _request,
    finishedAt: _date,
    endedEarly: last == StepResult.notReached,
    saveFailed: failed,
    onDone: () {},
    summary: RoutineRunSummary.of(
      _request.routine,
      [
        StepOutcome(StepResult.done, entryId: 1),
        StepOutcome(
          last,
          entryId: last == StepResult.done || last == StepResult.partlyDone
              ? 2
              : null,
        ),
      ],
      entries: {
        1: _entry('wall_slide', flags),
        if (last == StepResult.done || last == StepResult.partlyDone)
          2: _entry(
            'split_squat',
            [],
            skippedRight: last == StepResult.partlyDone,
          ),
      },
    ),
  ),
);

double _offset(WidgetTester tester) => tester
    .widget<Transform>(find.byKey(const Key('routine-summary-arrival')))
    .transform
    .getTranslation()
    .y;

void main() {
  setUpAll(() async {
    final content = await loadHomeContent(testAssetReader());
    const ids = ['wall_slide', 'split_squat'];
    _request = RoutineRunRequest(
      routine: Routine(
        name: 'Morning',
        steps: [
          for (final id in ids)
            RoutineStep(
              exerciseId: id,
              dose: Dose(sets: 1, reps: 2, restSeconds: 30),
            ),
        ],
      ),
      exercises: [
        for (final id in ids)
          (
            catalogue: content.catalogue.exercises[id]!,
            exercise: content.exercises.exercises[id]!,
          ),
      ],
    );
  });

  testWidgets(
    'saved sets include the self-reported side only once and tracked reps exclude it',
    (tester) async {
      useScreen(tester, tallScreen);
      await tester.pumpWidget(_page());
      expect(find.bySemanticsLabel('4 tracked reps'), findsOneWidget);
      expect(find.bySemanticsLabel('2 saved sets'), findsOneWidget);
      expect(
        find.bySemanticsLabel('2 of 2 exercises with saved sets'),
        findsOneWidget,
      );
      final heading = find.bySemanticsLabel('Focus for next time');
      expect(tester.getSemantics(heading).flagsCollection.isHeader, isTrue);
      expect(
        find.text('Wait, one elbow is lower. Keep them level.'),
        findsOneWidget,
      );
      expect(find.textContaining('on 2 reps of Wall slide'), findsOneWidget);
      expect(_offset(tester), greaterThan(0));
      await tester.pump(Motion.expand);
      expect(_offset(tester), 0);
      await tester.pumpWidget(_page());
      expect(_offset(tester), 0);
      await expectMeetsGuidelines(tester);
    },
  );

  testWidgets('no flagged reps or unknown rule gives no focus or raw rule id', (
    tester,
  ) async {
    for (final flags in [
      <String>[],
      ['unknown_id'],
    ]) {
      await tester.pumpWidget(_page(flags: flags));
      expect(find.text('Focus for next time'), findsNothing);
      expect(find.textContaining('unknown_id'), findsNothing);
      expect(
        find.byKey(const Key('routine-summary-stop-note')),
        findsOneWidget,
      );
    }
  });

  for (final result in StepResult.values) {
    testWidgets('no arrival on $result with an incomplete run or failed save', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page(last: result, failed: result == StepResult.done),
      );
      expect(_offset(tester), 0);
      if (result == StepResult.partlyDone) {
        expect(find.text('Partly done'), findsOneWidget);
        expect(find.bySemanticsLabel('4 tracked reps'), findsOneWidget);
      } else if (result != StepResult.done) {
        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.bySemanticsLabel('2 tracked reps'), findsOneWidget);
        expect(find.bySemanticsLabel('1 saved set'), findsOneWidget);
      }
    });
  }

  for (final scale in [1.0, 3.0]) {
    testWidgets('narrow summary at $scale with Reduce Motion', (tester) async {
      useScreen(tester, smallPhone, textScale: scale);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.runAsync(() async {
        await (FontLoader(Fonts.manrope)
              ..addFont(rootBundle.load('assets/fonts/Manrope-Variable.ttf')))
            .load();
      });
      await tester.pumpWidget(_page());
      expect(_offset(tester), 0);
      await expectPageReadable(tester);
      await expectReachable(tester, find.text('Focus for next time'));
      await expectReachable(
        tester,
        find.byKey(const Key('routine-summary-stop-note')),
      );
      await expectReachable(tester, find.text('Done'));
    });
  }
}
