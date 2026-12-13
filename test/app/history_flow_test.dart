import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/app/widgets/history_chart.dart';
import 'package:posture_coach/app/widgets/rep_row.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/history/exercise_history_repository.dart';
import 'package:posture_coach/features/history/history_empty.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/history_screen.dart';
import 'package:posture_coach/features/history/routine_repository.dart';
import 'package:posture_coach/features/history/routine_run_repository.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../support/accessibility.dart';
import '../support/test_content.dart';

/// The History screen on exercise entries (HE-1, M10: sections per
/// exercise with a chart) and delete-all (HE-3, NF-5; on About since D62).
void main() {
  late UserDataStore store;
  late SettingsRepository settings;
  // The shipped rule labels (HE-1). Read here, not through rootBundle, so
  // pumpAndSettle does not wait on an asset load.
  late ExerciseTable shipped;

  setUpAll(() async {
    shipped = await ExerciseTable.load(
      File('assets/exercises/rule_table.json').readAsStringSync(),
      (file) async => File('assets/exercises/$file').readAsString(),
    );
  });

  setUp(() {
    store = InMemoryUserDataStore();
    settings = InMemorySettingsRepository(completedOnboarding);
  });

  /// Starts the app with what [store] and [settings] hold now.
  Future<ProviderContainer> launch(WidgetTester tester) async {
    // A fresh widget tree, as after the app was closed.
    await tester.pumpWidget(const SizedBox());
    return pumpApp(
      tester,
      store: store,
      settings: settings,
      onboarding: await settings.loadOnboarding(),
      overrides: [exerciseTableProvider.overrideWith((ref) async => shipped)],
    );
  }

  group('history screen (M10)', () {
    /// Opens History from the tab bar on a tall screen, so every
    /// section of the lazy list is built.
    Future<ProviderContainer> openHistory(WidgetTester tester) async {
      useScreen(tester, tallScreen);
      final container = await launch(tester);
      await tapKey(tester, 'tab-History');
      expect(locationOf(container), Routes.history);
      expect(find.byType(HistoryScreen), findsOneWidget);
      // M10's list is History's Exercises view since R5.
      await tapKey(tester, 'segment-Exercises');
      return container;
    }

    testWidgets('shows the empty state with Browse exercises when there is '
        'no entry yet; delete all is on About (D62)', (tester) async {
      await openHistory(tester);
      expect(find.byKey(const ValueKey('history_empty')), findsOneWidget);
      expect(find.text(exercisesEmptyText), findsOneWidget);
      expect(
        find.byKey(const ValueKey('history_browse_exercises')),
        findsOneWidget,
      );
      expect(find.byType(HistoryChart), findsNothing);
      expect(find.byKey(const ValueKey('delete_all')), findsNothing);
    });

    testWidgets('one exercise with several entries: its chart (oldest '
        'first) then its entries newest first, with sets, reps, rep row, '
        'cues and rating (HE-1, FC-7)', (tester) async {
      final history = store.exerciseHistory;
      final first = await history.startEntry(
        testSet(
          'wall_slide',
          name: 'Wall slide',
          at: DateTime(2026, 11, 20, 9),
          flags: [
            [],
            ['uneven_elbow_height'],
            [],
          ],
        ),
      );
      await history.addSet(
        first,
        testSet(
          'wall_slide',
          name: 'Wall slide',
          at: DateTime(2026, 11, 20, 9, 3),
        ),
      );
      await history.finishEntry(first, DateTime(2026, 11, 20, 9, 6));
      await history.rateEntry(first, FeelRating.aboutRight);
      final second = await history.startEntry(
        testSet(
          'wall_slide',
          name: 'Wall slide',
          at: DateTime(2026, 11, 21, 18, 30),
        ),
      );
      await history.finishEntry(second, DateTime(2026, 11, 21, 18, 35));

      await openHistory(tester);
      expect(find.text('Wall slide'), findsOneWidget);
      final dates = tester
          .widgetList<Text>(find.textContaining('Nov 2026'))
          .map((t) => t.data)
          .toList();
      expect(dates, ['Sat 21 Nov 2026, 18:30', 'Fri 20 Nov 2026, 09:00']);
      // Chart above the entries.
      final chart = find.byKey(const ValueKey('history_chart_wall_slide'));
      expect(
        tester.getTopLeft(chart).dy,
        lessThan(tester.getTopLeft(find.byKey(ValueKey('entry_$second'))).dy),
      );
      final points = tester.widget<HistoryChart>(chart).points;
      expect(points.map((p) => p.entryId), [first, second]);
      expect(points.map((p) => (p.withoutCue, p.total)), [(4, 5), (2, 2)]);

      expect(find.byKey(ValueKey('sets_done_$first')), findsOneWidget);
      expect(find.text('2 sets'), findsOneWidget);
      expect(find.text('1 set'), findsOneWidget);
      expect(find.text('Set 1: 3 reps'), findsOneWidget);
      expect(find.text('Set 2: 2 reps'), findsOneWidget);
      expect(find.text('2 of 3 reps without a form cue'), findsOneWidget);
      expect(find.text('2: Elbows uneven'), findsOneWidget);
      expect(find.text('2 of 2 reps without a form cue'), findsNWidgets(2));
      expect(find.text('How it felt: About right'), findsOneWidget);
      // A one-set entry has no set number.
      expect(find.text('2 reps'), findsOneWidget);
      // One rep row per set: 3 + 2 + 2 markers.
      expect(find.byType(RepRowView), findsNWidgets(3));
      expect(find.byType(RepMarkerPill), findsNWidgets(7));
    });

    testWidgets('two exercises appear in home-catalogue order, whatever '
        'was done last', (tester) async {
      // Home lists wall slide (shoulders) before split squat (hips).
      await storeRun(store, 'wall_slide', at: DateTime(2026, 11, 20, 9));
      await storeRun(store, 'split_squat', at: DateTime(2026, 11, 22, 9));
      await openHistory(tester);
      final wall = find.byKey(const ValueKey('history_section_wall_slide'));
      final split = find.byKey(const ValueKey('history_section_split_squat'));
      expect(wall, findsOneWidget);
      expect(split, findsOneWidget);
      expect(tester.getTopLeft(wall).dy, lessThan(tester.getTopLeft(split).dy));
      expect(find.byType(HistoryChart), findsNWidgets(2));
    });

    testWidgets('the chart shows the last $historyChartEntries entries; the '
        'list shows them all', (tester) async {
      for (var day = 1; day <= 12; day++) {
        await storeRun(store, 'wall_slide', at: DateTime(2026, 11, day, 9));
      }
      await openHistory(tester);
      final chart = tester.widget<HistoryChart>(find.byType(HistoryChart));
      expect(chart.points, hasLength(historyChartEntries));
      expect(chart.points.first.startedAt, DateTime(2026, 11, 3, 9));
      expect(find.byType(RepRowView), findsNWidgets(12));
    });

    testWidgets('the chart has a text alternative listing each entry, '
        'counts only (NF-8)', (tester) async {
      final handle = tester.ensureSemantics();
      await storeRun(store, 'wall_slide', at: DateTime(2026, 11, 20, 9));
      await store.exerciseHistory.startEntry(
        testSet(
          'wall_slide',
          at: DateTime(2026, 11, 21, 9),
          flags: [
            ['uneven_elbow_height'],
            [],
          ],
        ),
      );
      await openHistory(tester);
      expect(
        find.bySemanticsLabel(
          'Last 2 runs, oldest first. '
          'Fri 20 Nov 2026, 09:00: 2 of 2 reps without a form cue. '
          'Sat 21 Nov 2026, 09:00: 1 of 2 reps without a form cue, ended '
          'before the end of the run.',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('an unfinished entry is listed with a note and counted in '
        'the chart (developer, M10)', (tester) async {
      final id = await storeRun(
        store,
        'wall_slide',
        at: DateTime(2026, 11, 20, 9),
        finished: false,
      );
      await openHistory(tester);
      expect(find.byKey(ValueKey('unfinished_$id')), findsOneWidget);
      expect(find.text('Ended before the end of the run'), findsOneWidget);
      final chart = tester.widget<HistoryChart>(find.byType(HistoryChart));
      expect(find.text('Latest · 20 Nov, 09:00 · Unfinished'), findsOneWidget);
      expect(find.textContaining('Previous ·'), findsNothing);
      expect(find.text('Recurring cue'), findsNothing);
      expect(chart.points.single.finished, isFalse);
      expect(chart.points.single.total, 2);
    });

    testWidgets('a finished entry has no unfinished note', (tester) async {
      final id = await storeRun(
        store,
        'wall_slide',
        at: DateTime(2026, 11, 20, 9),
      );
      await openHistory(tester);
      expect(find.byKey(ValueKey('unfinished_$id')), findsNothing);
    });

    testWidgets('a flagged rep shows its label from the exercise data, and '
        '"Form cue" for a rule with none, never the id (HE-1, RE-3)', (
      tester,
    ) async {
      await store.exerciseHistory.startEntry(
        testSet(
          'wall_slide',
          at: DateTime(2026, 11, 20, 9),
          flags: [
            ['uneven_elbow_height'],
            ['no_such_rule'],
          ],
        ),
      );
      await openHistory(tester);
      expect(find.text('1: Elbows uneven'), findsOneWidget);
      expect(find.text('2: Form cue'), findsOneWidget);
      expect(find.textContaining('no_such_rule'), findsNothing);
      expect(find.textContaining('uneven_elbow_height'), findsNothing);
    });

    testWidgets('a per-side set shows the tracked side, and the right side '
        'done, skipped or not recorded (D29)', (tester) async {
      final history = store.exerciseHistory;
      for (final done in [true, false, null]) {
        final id = await history.startEntry(
          testSet(
            'split_squat',
            at: DateTime(2026, 11, 20, 9),
            flags: [
              ['partial_depth'],
              [],
            ],
            coachedSide: Side.left,
          ),
        );
        if (done != null) {
          await history.addOtherSide(
            id,
            SelfReportedSide(side: Side.right, done: done),
          );
        }
      }
      await openHistory(tester);
      expect(find.text('Left side 2 reps (tracked)'), findsNWidgets(3));
      expect(find.text('Right side done, not tracked'), findsOneWidget);
      expect(find.text('Right side skipped'), findsOneWidget);
      expect(find.text('Right side not recorded'), findsOneWidget);
      expect(find.text('1: Shallow rep'), findsNWidgets(3));
    });

    testWidgets('a set coached on both sides (R6) shows each side with its '
        'own rep row, and no self-reported side', (tester) async {
      final history = store.exerciseHistory;
      final at = DateTime(2026, 11, 20, 9);
      final id = await history.startEntry(
        testSet(
          'split_squat',
          at: at,
          flags: [
            ['partial_depth'],
            [],
          ],
          coachedSide: Side.left,
        ),
      );
      await history.addSecondSide(
        id,
        testSet(
          'split_squat',
          at: at.add(const Duration(minutes: 1)),
          flags: [
            [],
            [],
            ['partial_depth'],
          ],
          coachedSide: Side.right,
        ),
      );
      await openHistory(tester);
      expect(find.text('Left side 2 reps (tracked)'), findsOneWidget);
      expect(find.text('Right side 3 reps (tracked)'), findsOneWidget);
      expect(find.byType(RepRowView), findsNWidgets(2));
      expect(find.text('1: Shallow rep'), findsOneWidget);
      expect(find.text('3: Shallow rep'), findsOneWidget);
      expect(find.textContaining('not recorded'), findsNothing);
      expect(find.textContaining('not tracked'), findsNothing);
    });

    testWidgets('About is not linked from History (developer, M10)', (
      tester,
    ) async {
      await storeRun(store, 'wall_slide', at: DateTime(2026, 11, 20, 9));
      await openHistory(tester);
      expect(find.byKey(const ValueKey('about_credits')), findsNothing);
      expect(find.text('About and credits'), findsNothing);
    });

    testWidgets('a read error says so and Try again reads again', (
      tester,
    ) async {
      final failing = _FailingRead(store.exerciseHistory);
      useScreen(tester, tallScreen);
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        store: store,
        settings: settings,
        onboarding: await settings.loadOnboarding(),
        overrides: [
          exerciseTableProvider.overrideWith((ref) async => shipped),
          exerciseHistoryRepositoryProvider.overrideWithValue(failing),
        ],
      );
      await tapKey(tester, 'tab-History');
      await tapKey(tester, 'segment-Exercises');
      expect(find.text("Your history couldn't be read."), findsOneWidget);
      failing.fail = false;
      await tapText(tester, 'Try again');
      expect(find.byKey(const ValueKey('history_empty')), findsOneWidget);
    });
  });

  group('delete all my data (HE-3, NF-5)', () {
    /// A rated run and the camera note seen, then History, then About
    /// (where delete-all is since D62) and the delete dialog.
    Future<ProviderContainer> withData(WidgetTester tester) async {
      await storeRun(
        store,
        'wall_slide',
        at: DateTime(2026, 11, 20, 9),
        rating: FeelRating.tooEasy,
      );
      final container = await launch(tester);
      await tapKey(tester, 'tab-History');
      await tapKey(tester, 'tab-Home');
      await tapKey(tester, 'open_about');
      await tapKey(tester, 'delete_all');
      expect(find.text('Delete all your data?'), findsOneWidget);
      return container;
    }

    testWidgets('the dialog names what is removed, and nothing that is gone '
        '(M8: no posture checks, programme or answers)', (tester) async {
      await withData(tester);
      final message = find.textContaining('This removes');
      expect(message, findsOneWidget);
      final text = tester.widget<Text>(message).data!;
      expect(text, contains('exercise history'));
      for (final gone in ['posture', 'programme', 'answers', 'set choices']) {
        expect(text, isNot(contains(gone)), reason: gone);
      }
    });

    testWidgets('after confirming: entries and onboarding are empty, and the '
        'app is back at the disclaimer', (tester) async {
      final container = await withData(tester);
      // History read the entry before the delete.
      expect(
        await container.read(exerciseEntriesProvider.future),
        hasLength(1),
      );
      await tapText(tester, 'Delete');

      expect(await store.exerciseHistory.entries(), isEmpty);
      // What the app holds is emptied too, so History reads empty (M10).
      expect(await container.read(exerciseEntriesProvider.future), isEmpty);
      expect(await settings.loadOnboarding(), const OnboardingRecord());
      expect(locationOf(container), Routes.disclaimer);
      expect(find.text(disclaimerTitle), findsOneWidget);

      // A restart finds nothing either.
      final restarted = await launch(tester);
      expect(locationOf(restarted), Routes.disclaimer);
    });

    testWidgets('the Last time line that the Exercises tab showed is gone '
        'afterwards (HO-1)', (tester) async {
      await storeRun(store, 'wall_slide', at: DateTime(2026, 11, 20, 9));
      final container = await launch(tester);
      await tapKey(tester, 'tab-Exercises');
      final card = find.byKey(const ValueKey('exercise_wall_slide'));
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      // Home read the entry, so delete-all must clear what it holds.
      expect(
        inCard(
          find.text('Last time: 20 Nov \u00b7 2 of 2 reps without a form cue'),
        ),
        findsOneWidget,
      );

      await tapKey(tester, 'tab-Home');
      await tapKey(tester, 'open_about');
      await tapKey(tester, 'delete_all');
      await tapText(tester, 'Delete');
      expect(locationOf(container), Routes.disclaimer);
      await tapText(tester, disclaimerAccept);
      // The first-run intro shows again (D62).
      expect(locationOf(container), Routes.intro);
      await tapKey(tester, 'intro_skip');
      expect(locationOf(container), Routes.home);
      expect(card, findsNothing);
      await tapKey(tester, 'tab-Exercises');
      expect(inCard(find.text('Not done yet')), findsOneWidget);
      expect(inCard(find.textContaining('Last time')), findsNothing);
    });

    testWidgets('a failed delete keeps everything and says so', (tester) async {
      store = _FailingDelete();
      final container = await withData(tester);
      await tapText(tester, 'Delete');
      expect(
        find.text("Your data couldn't be deleted. Please try again."),
        findsOneWidget,
      );
      expect(locationOf(container), Routes.about);
      expect(await store.exerciseHistory.entries(), hasLength(1));
    });

    testWidgets('Cancel keeps everything', (tester) async {
      final container = await withData(tester);
      await tapText(tester, 'Cancel');
      expect(locationOf(container), Routes.about);
      expect(await store.exerciseHistory.entries(), hasLength(1));
      expect(await settings.loadOnboarding(), completedOnboarding);
    });
  });
}

/// The in-memory store, but delete-all fails with an [Exception], as a
/// database error does.
final class _FailingDelete implements UserDataStore {
  final _inner = InMemoryUserDataStore();

  @override
  ExerciseHistoryRepository get exerciseHistory => _inner.exerciseHistory;

  @override
  RoutineRepository get routines => _inner.routines;

  @override
  RoutineRunRepository get routineRuns => _inner.routineRuns;

  @override
  Future<void> deleteAll() async => throw Exception('disk full');
}

/// Reads fail with an [Exception] until [fail] is cleared; everything else
/// goes to [_inner].
final class _FailingRead implements ExerciseHistoryRepository {
  _FailingRead(this._inner);

  final ExerciseHistoryRepository _inner;
  var fail = true;

  @override
  Future<List<ExerciseEntry>> entries() async {
    if (fail) throw Exception('disk error');
    return _inner.entries();
  }

  @override
  Future<int> startEntry(CompletedSet firstSet) => _inner.startEntry(firstSet);

  @override
  Future<void> addSet(int entryId, CompletedSet set) =>
      _inner.addSet(entryId, set);

  @override
  Future<void> addOtherSide(int entryId, SelfReportedSide other) =>
      _inner.addOtherSide(entryId, other);

  @override
  Future<void> addSecondSide(int entryId, CompletedSet second) =>
      _inner.addSecondSide(entryId, second);

  @override
  Future<void> finishEntry(int entryId, DateTime at) =>
      _inner.finishEntry(entryId, at);

  @override
  Future<void> rateEntry(int entryId, FeelRating rating) =>
      _inner.rateEntry(entryId, rating);

  @override
  Future<ExerciseEntry?> latestFinishedEntry(String exerciseId) =>
      _inner.latestFinishedEntry(exerciseId);
}
