import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/widgets/history_chart.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/history/exercise_trend.dart';
import 'package:posture_coach/features/history/history_view.dart';
import 'package:posture_coach/features/history/sample_history.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../../support/accessibility.dart';
import '../../support/test_content.dart';

void main() {
  late ExerciseTable table;
  final now = DateTime(2026, 12, 12, 16);
  setUpAll(() async {
    table = await ExerciseTable.load(
      File('assets/exercises/rule_table.json').readAsStringSync(),
      (file) => File('assets/exercises/$file').readAsString(),
    );
  });

  test(
    'one vote per entry, both coached sides, no generic labels or older votes',
    () {
      ExerciseEntry entry(int id, List<String> flags) {
        final left = testSet(
          'split_squat',
          at: now,
          coachedSide: Side.left,
          flags: [flags, flags],
        );
        return ExerciseEntry(
          id: id,
          exerciseId: 'split_squat',
          exerciseName: 'Split squat',
          startedAt: now,
          sets: [
            if (id == 12)
              left.withSecondSide(
                testSet(
                  'split_squat',
                  at: now,
                  coachedSide: Side.right,
                  flags: [
                    ['partial_depth'],
                    [],
                  ],
                ),
              )
            else
              left.withOtherSide(
                const SelfReportedSide(side: Side.right, done: true),
              ),
          ],
        );
      }

      final entries = [
        for (var i = 1; i <= 11; i++)
          entry(i, [
            'unknown',
            if (i < 3) 'trunk_lean',
            if (i == 11) 'partial_depth',
          ]),
        entry(12, ['unknown', 'trunk_lean']),
      ];
      final section = historySections(entries, []).single;
      expect(
        trendCountText(section.entries.first),
        '1 of 4 tracked reps without a form cue',
      );
      expect(
        trendCountText(section.entries[1]),
        '0 of 2 tracked reps without a form cue',
      );
      expect(
        recurringCueText(section, table),
        'Shallow rep in 2 of 10 entries with tracked reps',
      );
      expect(recurringCueText(section, null), isNull);
      expect(
        recurringCueText(
          historySections([
            entry(1, ['unknown']),
            entry(2, ['unknown']),
          ], []).single,
          table,
        ),
        isNull,
      );
    },
  );

  test('hold time and zero reps never create a ratio', () {
    ExerciseEntry single(CompletedSet set) => ExerciseEntry(
      exerciseId: set.exerciseId,
      exerciseName: set.exerciseName,
      startedAt: now,
      sets: [set],
    );
    expect(
      trendCountText(single(testSet('legacy', at: now, flags: []))),
      'No tracked reps',
    );
    expect(
      trendCountText(
        single(
          CompletedSet(
            exerciseId: 'hold',
            exerciseName: 'Hold',
            startedAt: now,
            finishedAt: now.add(const Duration(seconds: 40)),
            isHold: true,
            reps: [],
            held: const Duration(seconds: 40),
          ),
        ),
      ),
      'Held for 0:40',
    );
  });

  Future<void> open(WidgetTester tester, Size size, double scale) async {
    useScreen(tester, size, textScale: scale);
    final store = InMemoryUserDataStore();
    final settings = InMemorySettingsRepository(completedOnboarding);
    await addSampleHistory(store, now);
    await pumpApp(
      tester,
      store: store,
      settings: settings,
      overrides: [exerciseTableProvider.overrideWith((ref) async => table)],
    );
    await scrollAndTap(tester, find.byKey(const ValueKey('tab-History')));
    await scrollAndTap(tester, find.text('View exercise trends'));
    expect(await settings.loadHistoryView(), HistoryView.exercises);
  }

  testWidgets(
    'routine and single entries share one dated chart and cue summary',
    (tester) async {
      // Fit every seeded entry so the contrast check samples the text
      // itself, including the rows otherwise behind the floating tab bar.
      await open(tester, const Size(390, 6400), 1);
      final chart = tester.widget<HistoryChart>(
        find.byKey(const ValueKey('history_chart_wall_slide')),
      );
      expect(chart.points, hasLength(5));
      expect(find.text('Latest · 12 Dec, 15:00'), findsOneWidget);
      expect(find.text('Previous · 12 Dec, 13:00'), findsOneWidget);
      expect(
        find.text('19 of 20 tracked reps without a form cue'),
        findsWidgets,
      );
      expect(
        find.text('9 of 10 tracked reps without a form cue'),
        findsOneWidget,
      );
      expect(
        find.text('Elbows uneven in 2 of 5 entries with tracked reps'),
        findsOneWidget,
      );
      expect(
        readingOrder(tester).join(' '),
        contains('Elbows uneven in 2 of 5 entries with tracked reps'),
      );
      await expectMeetsGuidelines(tester);
    },
  );

  testWidgets('trend and details remain readable at 320pt with 3x text', (
    tester,
  ) async {
    await open(tester, smallPhone, 3);
    await expectPageReadable(tester);
    await expectReachable(
      tester,
      find.text('Elbows uneven in 2 of 5 entries with tracked reps'),
    );
  });
}
