import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/history_screen.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/intake/intake_controller.dart';
import 'package:posture_coach/features/intake/intake_screen.dart';
import 'package:posture_coach/features/intake/programme_content.dart';
import 'package:posture_coach/features/intake/professional_advice_screen.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/features/programme/programme_run.dart';
import 'package:posture_coach/features/programme/programme_screen.dart';

import '../support/test_content.dart';

/// Storage wired into the app (HE-1, HE-3, FC-7, RE-5): what the intake
/// and coaching store, what a restart brings back, and delete-all.
void main() {
  late DateTime now;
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
    now = DateTime(2026, 11, 20, 9);
    store = InMemoryUserDataStore();
    settings = InMemorySettingsRepository(completedOnboarding);
  });

  /// Starts the app as `main` does: with what [store] holds now.
  Future<ProviderContainer> launch(WidgetTester tester) async {
    // A fresh widget tree, as after the app was closed.
    await tester.pumpWidget(const SizedBox());
    return pumpApp(
      tester,
      store: store,
      settings: settings,
      onboarding: await settings.loadOnboarding(),
      stored: StoredAtStart(
        programme: await store.latestProgramme(),
        latestSession: await store.latestSession(),
      ),
      overrides: [
        clockProvider.overrideWithValue(() => now),
        exerciseTableProvider.overrideWith((ref) async => shipped),
      ],
    );
  }

  /// Shoulders only, no red flag: wall slide, 2 × 8.
  Future<void> answerIntake(WidgetTester tester, {bool redFlag = false}) async {
    await tapKey(tester, 'region_shoulders');
    await tapText(tester, 'Continue');
    if (redFlag) {
      await tapKey(tester, 'rf1_no');
      await tapKey(tester, 'rf2_yes');
      return;
    }
    await answerRedFlagsNo(tester);
    await tapKey(tester, 'time_long');
    await tapKey(tester, 'shoulders_more_no');
    await tapText(tester, 'View my programme');
    expect(find.byType(ProgrammeScreen), findsOneWidget);
  }

  ExerciseSummary wallSlide({List<List<String>> flags = const [[], []]}) =>
      ExerciseSummary(
        exerciseId: 'wall_slide',
        isHold: false,
        held: Duration.zero,
        reps: [
          for (final (i, f) in flags.indexed)
            RepResult(
              number: i + 1,
              completedAt: Duration(seconds: 2 * (i + 1)),
              flaggedRules: f,
            ),
        ],
      );

  /// Records a set as the coaching route does, and lets the save finish.
  Future<void> recordSet(
    WidgetTester tester,
    ProviderContainer container,
    ExerciseSummary summary,
  ) async {
    final started = now;
    now = now.add(const Duration(minutes: 2));
    await container
        .read(currentSessionProvider.notifier)
        .record(summary, exerciseName: 'Test wall slide', startedAt: started);
    await tester.pumpAndSettle();
  }

  group('programme', () {
    testWidgets('a generated programme is stored with its intake and '
        'rule-table version (RE-5)', (tester) async {
      final container = await launch(tester);
      await answerIntake(tester);
      await tester.pumpAndSettle();

      final saved = (await store.latestProgramme())!;
      expect(saved.ruleTableVersion, 'test-rules-1');
      expect(
        saved.programme,
        container.read(intakeControllerProvider).programme,
      );
      expect(saved.intake.regions, {'shoulders'});
      expect(saved.intake.answers, {'time': 'long', 'shoulders_more': 'no'});
      expect(saved.createdAt, now);
      expect(container.read(intakeControllerProvider).programmeId, saved.id);
    });

    testWidgets('a red-flag result is not stored (PR #7, NF-7)', (
      tester,
    ) async {
      await launch(tester);
      await answerIntake(tester, redFlag: true);
      expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
      expect(await store.latestProgramme(), isNull);
    });

    testWidgets('the app reopens at the stored programme (HE-1)', (
      tester,
    ) async {
      await launch(tester);
      await answerIntake(tester);
      await tester.pumpAndSettle();
      final saved = (await store.latestProgramme())!;

      final container = await launch(tester);
      expect(locationOf(container), Routes.programme);
      expect(find.text('2 × 8 reps'), findsOneWidget);
      expect(container.read(intakeControllerProvider).programmeId, saved.id);
      // The same programme: nothing new stored.
      expect((await store.latestProgramme())!.id, saved.id);
    });

    testWidgets('a changed rule table regenerates the programme from the '
        'stored intake and stores it with the new version', (tester) async {
      await launch(tester);
      await answerIntake(tester);
      await tester.pumpAndSettle();
      final current = (await store.latestProgramme())!;
      store = InMemoryUserDataStore();
      final old = SavedProgramme(
        id: 'old',
        createdAt: DateTime(2026, 11, 1),
        intake: current.intake,
        programme: Programme(
          ruleTableVersion: 'old-rules',
          sessionSeconds: current.programme.sessionSeconds,
          exercises: current.programme.exercises,
        ),
      );
      await store.saveProgramme(old);

      final container = await launch(tester);
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.programme);
      final latest = (await store.latestProgramme())!;
      expect(latest.id, isNot('old'));
      expect(latest.ruleTableVersion, 'test-rules-1');
      expect(container.read(intakeControllerProvider).programmeId, latest.id);
      expect((await store.programme('old'))!.ruleTableVersion, 'old-rules');
    });

    testWidgets('a stored intake the current questions no longer accept '
        'goes back to the intake', (tester) async {
      await launch(tester);
      await answerIntake(tester);
      await tester.pumpAndSettle();
      final current = (await store.latestProgramme())!;
      store = InMemoryUserDataStore();
      await store.saveProgramme(
        SavedProgramme(
          id: 'old',
          createdAt: DateTime(2026, 11, 1),
          intake: IntakeResponse(
            answeredAt: DateTime(2026, 11, 1),
            regions: {'shoulders'},
            // No answer to rf2: a question added since.
            redFlagAnswers: {'rf1': false},
            answers: current.intake.answers,
          ),
          programme: current.programme,
        ),
      );

      final container = await launch(tester);
      expect(locationOf(container), Routes.intake);
      expect(find.byType(IntakeScreen), findsOneWidget);
      expect(container.read(intakeControllerProvider).programme, isNull);
    });
    testWidgets('a stored intake that answers a question removed since '
        '(daily sitting time, D28) goes back to the intake', (tester) async {
      await launch(tester);
      await answerIntake(tester);
      await tester.pumpAndSettle();
      final current = (await store.latestProgramme())!;
      store = InMemoryUserDataStore();
      await store.saveProgramme(
        SavedProgramme(
          id: 'old',
          createdAt: DateTime(2026, 11, 1),
          intake: IntakeResponse(
            answeredAt: DateTime(2026, 11, 1),
            regions: {'shoulders'},
            redFlagAnswers: current.intake.redFlagAnswers,
            answers: {
              ...current.intake.answers,
              'sitting_time': 'six_hours_or_more',
            },
          ),
          programme: current.programme,
        ),
      );

      final container = await launch(tester);
      expect(tester.takeException(), isNull);
      expect(locationOf(container), Routes.intake);
      expect(find.byType(IntakeScreen), findsOneWidget);
      expect(container.read(intakeControllerProvider).programme, isNull);
    });
  });

  testWidgets('a stored programme is not restored from placeholder content '
      'in a build that refuses it (D19)', (tester) async {
    await launch(tester);
    await answerIntake(tester);
    await tester.pumpAndSettle();
    final saved = (await store.latestProgramme())!;

    await tester.pumpWidget(const SizedBox());
    final container = await pumpApp(
      tester,
      store: store,
      settings: settings,
      stored: StoredAtStart(programme: saved),
      allowPlaceholder: false,
      assets: testAssetReader({
        questionnairePath: jsonEncode(
          testQuestionnaireJson(status: 'placeholder'),
        ),
        rulesPath: jsonEncode(testRulesJson(status: 'placeholder')),
      }),
    );
    expect(container.read(intakeControllerProvider).programme, isNull);
    expect(locationOf(container), Routes.intake);
    expect(find.byType(ProgrammeScreen), findsNothing);
  });

  testWidgets('advice stays when the content gate is loaded again (NF-7)', (
    tester,
  ) async {
    // A stored programme that a reload of the content could restore.
    await launch(tester);
    await answerIntake(tester);
    await tester.pumpAndSettle();
    final saved = (await store.latestProgramme())!;
    await tester.pumpWidget(const SizedBox());
    final container = await pumpApp(
      tester,
      store: InMemoryUserDataStore(),
      settings: settings,
      onboarding: completedOnboarding,
    );
    await answerIntake(tester, redFlag: true);
    expect(
      container.read(intakeControllerProvider).advisedToSeeProfessional,
      isTrue,
    );

    container.read(storedAtStartProvider.notifier).state = StoredAtStart(
      programme: saved,
    );
    container.invalidate(contentGateProvider);
    await tester.pumpAndSettle();
    expect(
      container.read(intakeControllerProvider).advisedToSeeProfessional,
      isTrue,
    );
    expect(find.byType(ProfessionalAdviceScreen), findsOneWidget);
  });

  group('sessions', () {
    testWidgets('each set is stored with its rep flags; sets on one day '
        'share a session, which completes with the last set (HE-1, FC-7)', (
      tester,
    ) async {
      final container = await launch(tester);
      await answerIntake(tester);

      await recordSet(
        tester,
        container,
        wallSlide(
          flags: [
            [],
            ['trunk_lean', 'elbow_drop'],
            [],
          ],
        ),
      );
      var history = await store.sessions();
      expect(history, hasLength(1));
      expect(history.single.completed, isFalse);
      final set = history.single.sets.single;
      expect(set.exerciseId, 'wall_slide');
      expect(set.exerciseName, 'Test wall slide');
      expect(set.startedAt, DateTime(2026, 11, 20, 9));
      expect(set.finishedAt, DateTime(2026, 11, 20, 9, 2));
      expect(
        [for (final r in set.reps) r.flaggedRules],
        [
          <String>[],
          ['trunk_lean', 'elbow_drop'],
          <String>[],
        ],
      );
      expect(
        history.single.programmeId,
        container.read(intakeControllerProvider).programmeId,
      );

      await recordSet(tester, container, wallSlide());
      history = await store.sessions();
      expect(history, hasLength(1));
      expect(history.single.sets, hasLength(2));
      // Two sets of the only exercise: the programme is done.
      expect(history.single.completed, isTrue);

      now = DateTime(2026, 11, 21, 8);
      await recordSet(tester, container, wallSlide());
      history = await store.sessions();
      expect(history, hasLength(2));
      expect(history.first.startedAt, DateTime(2026, 11, 21, 8));
      expect(history.first.sets, hasLength(1));
    });

    testWidgets("after a restart the programme still shows today's sets", (
      tester,
    ) async {
      var container = await launch(tester);
      await answerIntake(tester);
      await recordSet(
        tester,
        container,
        wallSlide(
          flags: [
            ['r1'],
            [],
            [],
          ],
        ),
      );

      container = await launch(tester);
      expect(locationOf(container), Routes.programme);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('done_wall_slide'))).data,
        'Set 1 of 2 done: 3 reps, 1 with a form cue',
      );
      // The next set joins the same stored session.
      await recordSet(tester, container, wallSlide());
      final history = await store.sessions();
      expect(history, hasLength(1));
      expect(history.single.sets, hasLength(2));
      expect(history.single.completed, isTrue);

      now = DateTime(2026, 11, 21, 7);
      await launch(tester);
      expect(find.byKey(const ValueKey('done_wall_slide')), findsNothing);
    });

    testWidgets('without the database the programme says sets are not '
        'saved', (tester) async {
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        store: store,
        settings: settings,
        stored: const StoredAtStart(notSaved: true),
      );
      await answerIntake(tester);
      expect(find.byKey(const ValueKey('save_failed')), findsOneWidget);
    });

    testWidgets('a set that cannot be stored stays on screen with a note', (
      tester,
    ) async {
      store = _FailingSessions();
      final container = await launch(tester);
      await answerIntake(tester);
      await recordSet(tester, container, wallSlide());
      expect(find.byKey(const ValueKey('save_failed')), findsOneWidget);
      expect(find.byKey(const ValueKey('done_wall_slide')), findsOneWidget);
    });
  });

  group('finish session (D28)', () {
    Finder mainAction() => find.byKey(const ValueKey('main_action'));
    String mainLabel(WidgetTester tester) => tester
        .widget<Text>(
          find.descendant(of: mainAction(), matching: find.byType(Text)),
        )
        .data!;

    testWidgets('the main action is the next set, then Finish session, which '
        'stores the end and shows a summary', (tester) async {
      final container = await launch(tester);
      await answerIntake(tester);
      expect(mainLabel(tester), 'Start Test wall slide');
      expect(find.byKey(const ValueKey('finish_early')), findsNothing);

      await recordSet(tester, container, wallSlide());
      expect(mainLabel(tester), 'Start set 2 of 2: Test wall slide');
      // Finishing early is possible, but not the main action.
      expect(find.byKey(const ValueKey('finish_early')), findsOneWidget);

      await recordSet(tester, container, wallSlide());
      expect(mainLabel(tester), 'Finish session');
      expect(find.byKey(const ValueKey('finish_early')), findsNothing);
      // "Do another set" stays, as a secondary action.
      expect(
        find.widgetWithText(OutlinedButton, 'Do another set'),
        findsOneWidget,
      );

      now = DateTime(2026, 11, 20, 9, 10);
      await tapKey(tester, 'main_action');
      expect(locationOf(container), Routes.sessionFinished);
      expect(
        find.text('Well done, you did every exercise in your programme.'),
        findsOneWidget,
      );
      expect(find.text('Test wall slide: 2 of 2 sets'), findsOneWidget);
      expect(find.text('Set 1: 2 reps'), findsOneWidget);
      expect(find.text('Saved to your history.'), findsOneWidget);
      final stored = (await store.sessions()).single;
      expect(stored.finishedAt, DateTime(2026, 11, 20, 9, 10));
      expect(stored.completed, isTrue);

      await tapKey(tester, 'session_done');
      expect(locationOf(container), Routes.programme);
      // A fresh start: no sets shown, and the next set is a new session.
      expect(find.byKey(const ValueKey('done_wall_slide')), findsNothing);
      expect(
        find.byKey(const ValueKey('session_finished_note')),
        findsOneWidget,
      );
      expect(mainLabel(tester), 'Start Test wall slide');
      await recordSet(tester, container, wallSlide());
      final history = await store.sessions();
      expect(history, hasLength(2));
      expect(history.first.finishedAt, isNull);
      expect(history.first.sets, hasLength(1));
      expect(history.last.sets, hasLength(2));
    });

    testWidgets('finishing early keeps what was done, as partly done', (
      tester,
    ) async {
      final container = await launch(tester);
      await answerIntake(tester);
      await recordSet(tester, container, wallSlide());
      // A mis-tap is caught: Keep going leaves the session open.
      await tapKey(tester, 'finish_early');
      await tapText(tester, 'Keep going');
      expect(locationOf(container), Routes.programme);
      expect((await store.sessions()).single.finishedAt, isNull);

      await tapKey(tester, 'finish_early');
      await tapKey(tester, 'confirm_finish_early');
      expect(find.text('You finished part of your programme.'), findsOneWidget);
      expect(find.text('Test wall slide: 1 of 2 sets'), findsOneWidget);
      final stored = (await store.sessions()).single;
      expect(stored.completed, isFalse);
      expect(stored.finishedAt, isNotNull);
    });

    testWidgets('a finished session is not reopened after a restart', (
      tester,
    ) async {
      var container = await launch(tester);
      await answerIntake(tester);
      await recordSet(tester, container, wallSlide());
      await tapKey(tester, 'finish_early');
      await tapKey(tester, 'confirm_finish_early');

      container = await launch(tester);
      expect(locationOf(container), Routes.programme);
      expect(find.byKey(const ValueKey('done_wall_slide')), findsNothing);
      // Still says today's session is done, after the restart too.
      expect(
        find.byKey(const ValueKey('session_finished_note')),
        findsOneWidget,
      );
      await recordSet(tester, container, wallSlide());
      expect(await store.sessions(), hasLength(2));
      expect(find.byKey(const ValueKey('session_finished_note')), findsNothing);

      // Not on a later day.
      await tapKey(tester, 'finish_early');
      await tapKey(tester, 'confirm_finish_early');
      now = DateTime(2026, 11, 21, 8);
      await launch(tester);
      expect(find.byKey(const ValueKey('session_finished_note')), findsNothing);
    });

    testWidgets('Finish session right after a set ends the session that set '
        'went into, even while its save is still running', (tester) async {
      final container = await launch(tester);
      await answerIntake(tester);
      final notifier = container.read(currentSessionProvider.notifier);
      final saving = notifier.record(
        wallSlide(),
        exerciseName: 'Test wall slide',
        startedAt: now,
      );
      expect(notifier.finish(), isNotNull);
      await saving;
      await tester.pumpAndSettle();
      final stored = (await store.sessions()).single;
      expect(stored.sets, hasLength(1));
      expect(stored.finishedAt, isNotNull);
    });

    testWidgets('the summary cannot be opened without a finished session', (
      tester,
    ) async {
      final container = await launch(tester);
      await answerIntake(tester);
      routerOf(container).go(Routes.sessionFinished);
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.programme);
    });
  });

  group('the other side of a per-side set (D29)', () {
    /// Records a per-side set as the coaching route does: the coached side
    /// when it ends, then the other side as reported ([done] null: never
    /// answered).
    Future<void> perSideSet(
      WidgetTester tester,
      ProviderContainer container, {
      required bool? done,
    }) async {
      final notifier = container.read(currentSessionProvider.notifier);
      final started = now;
      now = now.add(const Duration(minutes: 2));
      await notifier.record(
        wallSlide(),
        exerciseName: 'Test wall slide',
        startedAt: started,
        coachedSide: Side.left,
      );
      if (done != null) {
        await notifier.recordOtherSide(
          SelfReportedSide(side: Side.right, done: done),
        );
      }
      await tester.pumpAndSettle();
    }

    testWidgets('Done on the last set completes the session in storage', (
      tester,
    ) async {
      final container = await launch(tester);
      await answerIntake(tester);
      await perSideSet(tester, container, done: true);
      await perSideSet(tester, container, done: null);
      expect((await store.sessions()).single.completed, isFalse);
      await container
          .read(currentSessionProvider.notifier)
          .recordOtherSide(
            const SelfReportedSide(side: Side.right, done: true),
          );
      await tester.pumpAndSettle();
      final stored = (await store.sessions()).single;
      expect(stored.completed, isTrue);
      expect([for (final s in stored.sets) s.countsAsFullSet], [true, true]);
    });

    testWidgets('after Skip the card offers the next set, not the same one', (
      tester,
    ) async {
      final container = await launch(tester);
      await answerIntake(tester);
      await perSideSet(tester, container, done: false);
      expect(find.widgetWithText(OutlinedButton, 'Start set 2'), findsOne);
      expect(
        find.text('Start set 2 of 2: Test wall slide'),
        findsOneWidget,
        reason: 'the main action moves on too',
      );
      expect((await store.sessions()).single.sets.single.selfReported, isNull);

      await perSideSet(tester, container, done: false);
      expect(find.widgetWithText(OutlinedButton, 'Do another set'), findsOne);
      expect(find.text('Finish session'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('done_wall_slide'))).data,
        startsWith('0 of 2 sets done.'),
      );
    });

    testWidgets('if the coached side failed to save, Done is not added to an '
        'earlier set', (tester) async {
      final flaky = _FlakyAddSet();
      store = flaky;
      final container = await launch(tester);
      await answerIntake(tester);
      // Skipped: stored without its other side.
      await perSideSet(tester, container, done: false);
      flaky.failAddSet = true;
      await perSideSet(tester, container, done: true);
      final sets = (await store.sessions()).single.sets;
      expect(sets, hasLength(1));
      expect(sets.single.selfReported, isNull);
      expect(find.byKey(const ValueKey('save_failed')), findsOneWidget);
    });
  });

  group('history screen', () {
    testWidgets('lists sessions newest first with sets and flagged reps', (
      tester,
    ) async {
      final container = await launch(tester);
      await answerIntake(tester);
      await recordSet(
        tester,
        container,
        wallSlide(
          flags: [
            [],
            ['trunk_lean'],
          ],
        ),
      );
      now = DateTime(2026, 11, 21, 18, 30);
      await recordSet(tester, container, wallSlide());

      await tapKey(tester, 'open_history');
      expect(locationOf(container), Routes.history);
      expect(find.byType(HistoryScreen), findsOneWidget);
      final dates = tester
          .widgetList<Text>(find.textContaining('Nov 2026'))
          .map((t) => t.data)
          .toList();
      expect(dates, ['Sat 21 Nov 2026, 18:30', 'Fri 20 Nov 2026, 09:00']);
      expect(
        find.text('Test wall slide: 2 reps, 1 with a form cue'),
        findsOneWidget,
      );
      expect(find.text('Form cues: rep 2 (Form cue)'), findsOneWidget);
      expect(find.text('Test wall slide: 2 reps'), findsOneWidget);
    });

    testWidgets('a flagged rep shows its label from the exercise data, and '
        '"Form cue" for a rule with none, never the id (HE-1, RE-3)', (
      tester,
    ) async {
      final container = await launch(tester);
      await answerIntake(tester);
      await recordSet(
        tester,
        container,
        wallSlide(
          flags: [
            ['uneven_elbow_height'],
            ['no_such_rule'],
          ],
        ),
      );
      await tapKey(tester, 'open_history');
      expect(
        find.text('Form cues: rep 1 (Elbows uneven), rep 2 (Form cue)'),
        findsOneWidget,
      );
      expect(find.textContaining('no_such_rule'), findsNothing);
      expect(find.textContaining('uneven_elbow_height'), findsNothing);
    });

    testWidgets('a per-side set shows the tracked side and the self-reported '
        'side apart (D29)', (tester) async {
      final container = await launch(tester);
      await answerIntake(tester);
      final notifier = container.read(currentSessionProvider.notifier);
      for (final done in [true, false]) {
        await notifier.record(
          wallSlide(
            flags: [
              ['knee_forward'],
              [],
            ],
          ),
          exerciseName: 'Split squat',
          startedAt: now,
          coachedSide: Side.left,
        );
        await notifier.recordOtherSide(
          SelfReportedSide(side: Side.right, done: done),
        );
      }
      await tester.pumpAndSettle();
      await tapKey(tester, 'open_history');
      expect(
        find.text(
          'Split squat: Left side 2 reps, 1 with a form cue (tracked); '
          'right side done, not tracked',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          // Skip is not stored (D29), so history can't tell it from a
          // right side never answered.
          'Split squat: Left side 2 reps, 1 with a form cue (tracked); '
          'right side not recorded',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Form cues, left side: rep 1 (Form cue)'),
        findsNWidgets(2),
      );
    });

    testWidgets('shows a note when there is no session yet', (tester) async {
      await launch(tester);
      await answerIntake(tester);
      await tapKey(tester, 'open_history');
      expect(find.byKey(const ValueKey('history_empty')), findsOneWidget);
    });
  });

  group('delete all my data (HE-3, NF-5)', () {
    /// Stored data, then a restart, so the app holds what it read at
    /// start-up too.
    Future<ProviderContainer> withData(WidgetTester tester) async {
      var container = await launch(tester);
      await answerIntake(tester);
      await recordSet(tester, container, wallSlide());
      container = await launch(tester);
      expect(container.read(programmeRunProvider), isNotEmpty);
      await tapKey(tester, 'open_history');
      await tapKey(tester, 'delete_all');
      expect(find.text('Delete all your data?'), findsOneWidget);
      return container;
    }

    testWidgets('after confirming: history, intake, programme and onboarding '
        'are empty, and the app is back at the disclaimer', (tester) async {
      final container = await withData(tester);
      await tapKey(tester, 'confirm_delete_all');

      expect(await store.sessions(), isEmpty);
      expect(await store.latestProgramme(), isNull);
      expect(await settings.loadOnboarding(), const OnboardingRecord());
      expect(locationOf(container), Routes.welcome);
      final intake = container.read(intakeControllerProvider);
      expect(intake.programme, isNull);
      expect(intake.regions, isEmpty);
      expect(container.read(programmeRunProvider), isEmpty);

      // A restart finds nothing either.
      final restarted = await launch(tester);
      expect(locationOf(restarted), Routes.welcome);
    });

    testWidgets('before a programme exists, the intake app bar deletes '
        'everything the same way and returns to the disclaimer (HE-3)', (
      tester,
    ) async {
      await store.savePostureCheck(
        SavedPostureCheck(
          checkedAt: now,
          nearSide: Side.left,
          captures: 3,
          values: {
            PostureMeasure.headAngle: 40,
            PostureMeasure.shoulderAheadOfHip: 0.08,
          },
        ),
      );
      final container = await launch(tester);
      await tapKey(tester, 'region_shoulders');
      expect(container.read(intakeControllerProvider).programme, isNull);

      await tapKey(tester, 'delete_all_intake');
      expect(find.text('Delete all your data?'), findsOneWidget);
      await tapKey(tester, 'confirm_delete_all');

      expect(await store.postureChecks(), isEmpty);
      expect(await store.sessions(), isEmpty);
      expect(await store.latestProgramme(), isNull);
      expect(await settings.loadOnboarding(), const OnboardingRecord());
      expect(locationOf(container), Routes.welcome);
      expect(container.read(intakeControllerProvider).regions, isEmpty);

      // A restart finds nothing either.
      final restarted = await launch(tester);
      expect(locationOf(restarted), Routes.welcome);
      expect(await store.postureChecks(), isEmpty);
    });

    testWidgets('a failed delete keeps everything and says so', (tester) async {
      store = _FailingSessions(failDelete: true);
      final container = await withData(tester);
      await tapKey(tester, 'confirm_delete_all');
      expect(
        find.text("Your data couldn't be deleted. Please try again."),
        findsOneWidget,
      );
      expect(locationOf(container), Routes.history);
      expect(container.read(intakeControllerProvider).programme, isNotNull);
      expect(await store.latestProgramme(), isNotNull);
    });

    testWidgets('Cancel keeps everything', (tester) async {
      final container = await withData(tester);
      await tapText(tester, 'Cancel');
      expect(locationOf(container), Routes.history);
      expect(await store.sessions(), hasLength(1));
      expect(await store.latestProgramme(), isNotNull);
      expect(await settings.loadOnboarding(), completedOnboarding);
    });
  });
}

/// Like the in-memory store, but [addSet] fails while [failAddSet].
final class _FlakyAddSet implements UserDataStore {
  final _inner = InMemoryUserDataStore();

  @override
  Future<void> savePostureCheck(SavedPostureCheck check) =>
      _inner.savePostureCheck(check);

  @override
  Future<List<SavedPostureCheck>> postureChecks() => _inner.postureChecks();
  var failAddSet = false;

  @override
  Future<int> startSession({
    required String programmeId,
    required DateTime startedAt,
  }) => _inner.startSession(programmeId: programmeId, startedAt: startedAt);

  @override
  Future<void> addSet(int sessionId, CompletedSet set) async =>
      failAddSet ? throw Exception('disk full') : _inner.addSet(sessionId, set);

  @override
  Future<void> addOtherSide(int sessionId, SelfReportedSide other) =>
      _inner.addOtherSide(sessionId, other);

  @override
  Future<void> markCompleted(int sessionId) => _inner.markCompleted(sessionId);

  @override
  Future<void> finishSession(int sessionId, DateTime at) =>
      _inner.finishSession(sessionId, at);

  @override
  Future<void> rateSession(int sessionId, FeelRating rating) =>
      _inner.rateSession(sessionId, rating);

  @override
  Future<SetLevel> setLevel(String programmeId) => _inner.setLevel(programmeId);

  @override
  Future<void> saveSetLevel(String programmeId, SetLevel level) =>
      _inner.saveSetLevel(programmeId, level);

  @override
  Future<List<SessionRecord>> sessions() => _inner.sessions();

  @override
  Future<SessionRecord?> latestSession() => _inner.latestSession();

  @override
  Future<void> saveProgramme(SavedProgramme programme) =>
      _inner.saveProgramme(programme);

  @override
  Future<SavedProgramme?> latestProgramme() => _inner.latestProgramme();

  @override
  Future<SavedProgramme?> programme(String id) => _inner.programme(id);

  @override
  Future<void> deleteAll() => _inner.deleteAll();
}

/// Programmes store; sessions do not, and with [failDelete] neither does
/// delete-all. Throws an [Exception], as a database error does.
final class _FailingSessions implements UserDataStore {
  _FailingSessions({this.failDelete = false});

  final bool failDelete;
  final _inner = InMemoryUserDataStore();

  @override
  Future<void> savePostureCheck(SavedPostureCheck check) =>
      _inner.savePostureCheck(check);

  @override
  Future<List<SavedPostureCheck>> postureChecks() => _inner.postureChecks();

  @override
  Future<int> startSession({
    required String programmeId,
    required DateTime startedAt,
  }) async => failDelete
      ? _inner.startSession(programmeId: programmeId, startedAt: startedAt)
      : throw Exception('disk full');

  @override
  Future<void> addSet(int sessionId, CompletedSet set) =>
      _inner.addSet(sessionId, set);

  @override
  Future<void> addOtherSide(int sessionId, SelfReportedSide other) =>
      _inner.addOtherSide(sessionId, other);

  @override
  Future<void> markCompleted(int sessionId) => _inner.markCompleted(sessionId);

  @override
  Future<void> finishSession(int sessionId, DateTime at) =>
      _inner.finishSession(sessionId, at);

  @override
  Future<void> rateSession(int sessionId, FeelRating rating) =>
      _inner.rateSession(sessionId, rating);

  @override
  Future<SetLevel> setLevel(String programmeId) => _inner.setLevel(programmeId);

  @override
  Future<void> saveSetLevel(String programmeId, SetLevel level) =>
      _inner.saveSetLevel(programmeId, level);

  @override
  Future<List<SessionRecord>> sessions() => _inner.sessions();

  @override
  Future<SessionRecord?> latestSession() => _inner.latestSession();

  @override
  Future<void> saveProgramme(SavedProgramme programme) =>
      _inner.saveProgramme(programme);

  @override
  Future<SavedProgramme?> latestProgramme() => _inner.latestProgramme();

  @override
  Future<SavedProgramme?> programme(String id) => _inner.programme(id);

  @override
  Future<void> deleteAll() async =>
      failDelete ? throw Exception('disk full') : _inner.deleteAll();
}
