import 'dart:async';
import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/intake/intake_controller.dart';
import 'package:posture_coach/features/intake/programme_content.dart';
import 'package:posture_coach/features/programme/programme_run.dart';
import 'package:posture_coach/features/programme/programme_screen.dart';
import 'package:posture_coach/features/programme/set_progression.dart';

import '../support/test_content.dart';

/// D30 / RE-6 in the app: every exercise starts at 1 set; the summary asks
/// "How did that feel?" once per session; Too easy or About right offers 2
/// sets next session, which the user accepts or declines; Too hard or no
/// rating keeps 1 set. HE-1: history shows each session's rating. HE-3:
/// delete-all clears ratings and set levels.
void main() {
  late DateTime now;
  late UserDataStore store;

  setUp(() {
    now = DateTime(2026, 11, 26, 9);
    store = InMemoryUserDataStore();
  });

  /// The test rule table with wall slide at 1 set, as D30 ships it.
  AssetReader oneSetContent() {
    final rules = testRulesJson();
    for (final e
        in (rules['exercises']! as List).cast<Map<String, Object?>>()) {
      (e['dosage']! as Map<String, Object?>)['sets'] = 1;
    }
    return testAssetReader({
      questionnairePath: jsonEncode(testQuestionnaireJson()),
      rulesPath: jsonEncode(rules),
    });
  }

  /// Starts the app as `main` does, with what [store] holds now.
  Future<ProviderContainer> launch(
    WidgetTester tester, {
    AssetReader? assets,
  }) async {
    await tester.pumpWidget(const SizedBox());
    final programme = await store.latestProgramme();
    return pumpApp(
      tester,
      store: store,
      assets: assets ?? oneSetContent(),
      stored: StoredAtStart(
        programme: programme,
        latestSession: await store.latestSession(),
        setLevel: programme == null ? null : await store.setLevel(programme.id),
      ),
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
  }

  /// Shoulders only, long session, no extra sets: wall slide 1 × 8.
  Future<void> answerIntake(WidgetTester tester) async {
    await tapKey(tester, 'region_shoulders');
    await tapText(tester, 'Continue');
    await answerRedFlagsNo(tester);
    await tapKey(tester, 'time_long');
    await tapKey(tester, 'shoulders_more_no');
    await tapText(tester, 'View my programme');
    expect(find.byType(ProgrammeScreen), findsOneWidget);
  }

  final wallSlide = ExerciseSummary(
    exerciseId: 'wall_slide',
    isHold: false,
    held: Duration.zero,
    reps: [
      for (var i = 1; i <= 2; i++)
        RepResult(
          number: i,
          completedAt: Duration(seconds: 2 * i),
          flaggedRules: const [],
        ),
    ],
  );

  Future<void> recordSet(WidgetTester tester, ProviderContainer c) async {
    final started = now;
    now = now.add(const Duration(minutes: 2));
    await c
        .read(currentSessionProvider.notifier)
        .record(wallSlide, exerciseName: 'Test wall slide', startedAt: started);
    await tester.pumpAndSettle();
  }

  /// Does every set of the programme and taps Finish session.
  Future<void> doSessionAndFinish(
    WidgetTester tester,
    ProviderContainer c,
  ) async {
    final sets = c.read(activeProgrammeProvider)!.exercises.single.sets;
    for (var i = 0; i < sets; i++) {
      await recordSet(tester, c);
    }
    await tapKey(tester, 'main_action');
    expect(locationOf(c), Routes.sessionFinished);
  }

  Future<void> leaveSummary(WidgetTester tester, ProviderContainer c) async {
    await tapKey(tester, 'session_done');
    expect(locationOf(c), Routes.programme);
  }

  Finder offer() => find.byKey(const ValueKey('set_offer'));

  testWidgets('a new programme starts at 1 set (RE-6)', (tester) async {
    final c = await launch(tester);
    await answerIntake(tester);
    expect(find.text('1 × 8 reps'), findsOneWidget);
    expect(offer(), findsNothing);
    expect(c.read(setLevelProvider), SetLevel());
  });

  group('the summary asks "How did that feel?" (D30)', () {
    testWidgets('once, with three answers and the pain note', (tester) async {
      final c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);

      expect(find.text('How did that feel?'), findsOneWidget);
      for (final label in ['Too easy', 'About right', 'Too hard']) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
      }
      expect(
        find.text(
          'If an exercise caused pain, stop doing it and speak to a health '
          'professional.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('feel_thanks')), findsNothing);
    });

    testWidgets('the answer is stored with the session and can be changed '
        'before leaving', (tester) async {
      final c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);

      await tapKey(tester, 'feel_tooHard');
      expect(find.byKey(const ValueKey('feel_thanks')), findsOneWidget);
      expect(
        tester.widget<ChoiceChip>(find.byKey(const ValueKey('feel_tooHard'))),
        isA<ChoiceChip>().having((c) => c.selected, 'selected', isTrue),
      );
      expect((await store.latestSession())!.feelRating, FeelRating.tooHard);

      await tapKey(tester, 'feel_aboutRight');
      expect((await store.latestSession())!.feelRating, FeelRating.aboutRight);
      expect((await store.sessions()), hasLength(1));
    });

    testWidgets('it is optional: leaving without an answer stores none and '
        'makes no offer', (tester) async {
      final c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);
      await leaveSummary(tester, c);

      expect((await store.latestSession())!.feelRating, isNull);
      expect(offer(), findsNothing);
      expect(find.text('1 × 8 reps'), findsOneWidget);
    });
  });

  group('the next session (RE-6)', () {
    for (final rating in [FeelRating.tooEasy, FeelRating.aboutRight]) {
      testWidgets('after ${rating.name}, 2 sets are offered; accepting '
          'makes every exercise 2 sets and is stored', (tester) async {
        final c = await launch(tester);
        await answerIntake(tester);
        await doSessionAndFinish(tester, c);
        await tapKey(tester, 'feel_${rating.name}');
        await leaveSummary(tester, c);

        expect(offer(), findsOneWidget);
        expect(find.text('Ready for 2 sets?'), findsOneWidget);
        await tapKey(tester, 'accept_offer');

        expect(offer(), findsNothing);
        expect(find.text('2 × 8 reps'), findsOneWidget);
        expect(find.text(moreSetsReason(2)), findsOneWidget);
        final id = c.read(intakeControllerProvider).programmeId!;
        final session = (await store.latestSession())!.id;
        expect(
          await store.setLevel(id),
          SetLevel(sets: 2, offerAnsweredAfter: session),
        );

        // The session that follows is 2 sets long (D28 main action).
        await recordSet(tester, c);
        expect(
          find.widgetWithText(
            FilledButton,
            'Start set 2 of 2: Test wall slide',
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('declining keeps 1 set, is stored, and the offer does not '
        'come back for that session, even after a restart', (tester) async {
      final c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);
      await tapKey(tester, 'feel_tooEasy');
      await leaveSummary(tester, c);

      await tapKey(tester, 'decline_offer');
      expect(offer(), findsNothing);
      expect(find.text('1 × 8 reps'), findsOneWidget);
      final id = c.read(intakeControllerProvider).programmeId!;
      expect((await store.setLevel(id)).sets, 1);

      now = now.add(const Duration(days: 1));
      await launch(tester);
      expect(offer(), findsNothing);
      expect(find.text('1 × 8 reps'), findsOneWidget);
    });

    testWidgets('after Too hard, no offer and 1 set stays', (tester) async {
      final c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);
      await tapKey(tester, 'feel_tooHard');
      await leaveSummary(tester, c);

      expect(offer(), findsNothing);
      expect(find.text('1 × 8 reps'), findsOneWidget);
      expect(c.read(setLevelProvider).sets, 1);
    });

    testWidgets('an accepted level survives a restart, and at 2 sets nothing '
        'more is offered (v1 cap)', (tester) async {
      var c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);
      await tapKey(tester, 'feel_aboutRight');
      await leaveSummary(tester, c);
      await tapKey(tester, 'accept_offer');

      now = now.add(const Duration(days: 1));
      c = await launch(tester);
      expect(find.text('2 × 8 reps'), findsOneWidget);
      await doSessionAndFinish(tester, c);
      await tapKey(tester, 'feel_tooEasy');
      await leaveSummary(tester, c);
      expect(offer(), findsNothing);
      expect(find.text('2 × 8 reps'), findsOneWidget);
    });

    testWidgets('the offer waits for the session to be over: it is gone once '
        'a set starts the next session', (tester) async {
      final c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);
      await tapKey(tester, 'feel_aboutRight');
      await leaveSummary(tester, c);
      expect(offer(), findsOneWidget);

      await recordSet(tester, c);
      expect(offer(), findsNothing);
      expect(c.read(setOfferProvider), isNull);
    });

    testWidgets('no offer when 2 sets would not fit the session time (RE-4)', (
      tester,
    ) async {
      // A 2-minute session with 10 s per rep: wall slide 1 × 8 is 80 s,
      // 2 × 8 is 160 s. (Split squat, 2 × 20 s holds, keeps the shortest
      // programme within 120 s, as the engine requires.)
      final questions = testQuestionnaireJson();
      final time = (questions['questions']! as List).first as Map;
      (time['options'] as List).first['minutes'] = 2;
      final rules = testRulesJson();
      final timing = rules['timing']! as Map<String, Object?>;
      timing['secondsPerRep'] = 10;
      for (final e in (rules['exercises']! as List).cast<Map>()) {
        (e['dosage'] as Map)['sets'] = 1;
      }
      final c = await launch(
        tester,
        assets: testAssetReader({
          questionnairePath: jsonEncode(questions),
          rulesPath: jsonEncode(rules),
        }),
      );
      await tapKey(tester, 'region_shoulders');
      await tapText(tester, 'Continue');
      await answerRedFlagsNo(tester);
      await tapKey(tester, 'time_short');
      await tapKey(tester, 'shoulders_more_no');
      await tapText(tester, 'View my programme');
      expect(find.text('1 × 8 reps'), findsOneWidget);
      await doSessionAndFinish(tester, c);
      await tapKey(tester, 'feel_tooEasy');
      await leaveSummary(tester, c);
      expect(offer(), findsNothing);
    });
  });

  testWidgets('Finish before the first save returns its session id still '
      'ties the offer to the stored session', (tester) async {
    final slow = _SlowStart();
    store = slow;
    final c = await launch(tester);
    await answerIntake(tester);

    slow.hold = Completer<void>();
    final started = now;
    now = now.add(const Duration(minutes: 2));
    final saving = c
        .read(currentSessionProvider.notifier)
        .record(wallSlide, exerciseName: 'Test wall slide', startedAt: started);
    await tester.pumpAndSettle();
    // startSession has not returned: Finish while the id is unknown.
    await tapKey(tester, 'main_action');
    expect(locationOf(c), Routes.sessionFinished);
    expect(c.read(currentSessionProvider).finished!.id, 0);
    slow.hold!.complete();
    await saving;
    await tester.pumpAndSettle();

    final stored = (await store.latestSession())!;
    expect(c.read(currentSessionProvider).finished!.id, stored.id);
    await tapKey(tester, 'feel_aboutRight');
    await leaveSummary(tester, c);
    await tapKey(tester, 'decline_offer');
    final id = c.read(intakeControllerProvider).programmeId!;
    expect((await store.setLevel(id)).offerAnsweredAfter, stored.id);

    // Not offered again for the same session after a restart.
    now = now.add(const Duration(days: 1));
    await launch(tester);
    expect(offer(), findsNothing);
  });

  group('history and delete-all', () {
    testWidgets('history shows the rating of each rated session (HE-1)', (
      tester,
    ) async {
      final c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);
      await tapKey(tester, 'feel_tooHard');
      await leaveSummary(tester, c);
      now = now.add(const Duration(hours: 2));
      await doSessionAndFinish(tester, c);
      await leaveSummary(tester, c);

      await tapKey(tester, 'open_history');
      final sessions = await store.sessions();
      expect(sessions, hasLength(2));
      expect(find.text('How it felt: Too hard'), findsOneWidget);
      expect(find.byKey(ValueKey('feel_${sessions.last.id}')), findsOneWidget);
      // The unrated session shows no rating line.
      expect(find.byKey(ValueKey('feel_${sessions.first.id}')), findsNothing);
    });

    testWidgets('delete-all clears ratings and the set level (HE-3)', (
      tester,
    ) async {
      final c = await launch(tester);
      await answerIntake(tester);
      await doSessionAndFinish(tester, c);
      await tapKey(tester, 'feel_aboutRight');
      await leaveSummary(tester, c);
      await tapKey(tester, 'accept_offer');
      final id = c.read(intakeControllerProvider).programmeId!;
      expect((await store.setLevel(id)).sets, 2);

      await tapKey(tester, 'open_history');
      await tapKey(tester, 'delete_all');
      await tapKey(tester, 'confirm_delete_all');

      expect(await store.sessions(), isEmpty);
      expect(await store.setLevel(id), SetLevel());
      expect(c.read(setLevelProvider), SetLevel());
      expect(c.read(setOfferProvider), isNull);
    });
  });
}

/// The in-memory store, but [startSession] waits for [hold] when set.
final class _SlowStart implements UserDataStore {
  final _inner = InMemoryUserDataStore();

  @override
  Future<void> savePostureCheck(SavedPostureCheck check) =>
      _inner.savePostureCheck(check);

  @override
  Future<List<SavedPostureCheck>> postureChecks() => _inner.postureChecks();
  Completer<void>? hold;

  @override
  Future<int> startSession({
    required String programmeId,
    required DateTime startedAt,
  }) async {
    await hold?.future;
    return _inner.startSession(programmeId: programmeId, startedAt: startedAt);
  }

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
  Future<void> deleteAll() => _inner.deleteAll();
}
