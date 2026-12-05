import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/exercise/set_offer.dart';
import 'package:posture_coach/features/history/exercise_history_repository.dart';
import 'package:posture_coach/features/history/history_screen.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../support/test_content.dart';

/// The History screen on exercise entries (HE-1, a minimal list until M10)
/// and delete-all (HE-3, NF-5).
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

  group('history screen', () {
    testWidgets('opens from the home app bar and lists entries newest first '
        'with their sets, form cues and rating', (tester) async {
      final history = store.exerciseHistory;
      final first = await history.startEntry(
        testSet(
          'wall_slide',
          name: 'Wall slide',
          at: DateTime(2026, 11, 20, 9),
          flags: [
            [],
            ['uneven_elbow_height'],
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
      await history.startEntry(
        testSet(
          'wall_slide',
          name: 'Wall slide',
          at: DateTime(2026, 11, 21, 18, 30),
        ),
      );

      final container = await launch(tester);
      await tapKey(tester, 'open_history');
      expect(locationOf(container), Routes.history);
      expect(find.byType(HistoryScreen), findsOneWidget);
      final dates = tester
          .widgetList<Text>(find.textContaining('Nov 2026'))
          .map((t) => t.data)
          .toList();
      expect(dates, ['Sat 21 Nov 2026, 18:30', 'Fri 20 Nov 2026, 09:00']);
      expect(find.text('Set 1: 2 reps, 1 with a form cue'), findsOneWidget);
      expect(find.text('Form cues: rep 2 (Elbows uneven)'), findsOneWidget);
      expect(find.text('Set 2: 2 reps'), findsOneWidget);
      expect(find.text('How it felt: About right'), findsOneWidget);
      // A one-set entry has no set number.
      expect(find.text('2 reps'), findsOneWidget);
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
      await launch(tester);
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
      final history = store.exerciseHistory;
      for (final done in [true, null]) {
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
            const SelfReportedSide(side: Side.right, done: true),
          );
        }
      }
      await launch(tester);
      await tapKey(tester, 'open_history');
      expect(
        find.text(
          'Left side 2 reps, 1 with a form cue (tracked); right side done, '
          'not tracked',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          // Skip is not stored (D29), so history can't tell it from a
          // right side never answered.
          'Left side 2 reps, 1 with a form cue (tracked); right side not '
          'recorded',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Form cues, left side: rep 1 (Shallow rep)'),
        findsNWidgets(2),
      );
    });

    testWidgets('shows a note when there is no entry yet', (tester) async {
      await launch(tester);
      await tapKey(tester, 'open_history');
      expect(find.byKey(const ValueKey('history_empty')), findsOneWidget);
    });
  });

  group('delete all my data (HE-3, NF-5)', () {
    /// A rated run, an accepted second set and the camera note seen, then
    /// History and the delete dialog.
    Future<ProviderContainer> withData(WidgetTester tester) async {
      final entry = await storeRun(
        store,
        'wall_slide',
        at: DateTime(2026, 11, 20, 9),
        rating: FeelRating.tooEasy,
      );
      await store.exerciseHistory.saveSetLevel(
        'wall_slide',
        SetLevel(sets: 2, offerAnsweredAfter: entry),
      );
      final container = await launch(tester);
      // Read once, so delete-all must clear what the app holds too.
      expect(
        (await container.read(
          exerciseSetLevelProvider('wall_slide').future,
        )).sets,
        2,
      );
      await tapKey(tester, 'open_history');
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
      for (final gone in ['posture', 'programme', 'answers']) {
        expect(text, isNot(contains(gone)), reason: gone);
      }
    });

    testWidgets('after confirming: entries, set levels and onboarding are '
        'empty, and the app is back at the disclaimer', (tester) async {
      final container = await withData(tester);
      await tapKey(tester, 'confirm_delete_all');

      expect(await store.exerciseHistory.entries(), isEmpty);
      expect((await store.exerciseHistory.setLevel('wall_slide')).sets, 1);
      expect(await settings.loadOnboarding(), const OnboardingRecord());
      expect(locationOf(container), Routes.disclaimer);
      expect(find.text(disclaimerTitle), findsOneWidget);
      expect(
        (await container.read(
          exerciseSetLevelProvider('wall_slide').future,
        )).sets,
        1,
      );

      // A restart finds nothing either.
      final restarted = await launch(tester);
      expect(locationOf(restarted), Routes.disclaimer);
    });

    testWidgets('a failed delete keeps everything and says so', (tester) async {
      store = _FailingDelete();
      final container = await withData(tester);
      await tapKey(tester, 'confirm_delete_all');
      expect(
        find.text("Your data couldn't be deleted. Please try again."),
        findsOneWidget,
      );
      expect(locationOf(container), Routes.history);
      expect(await store.exerciseHistory.entries(), hasLength(1));
    });

    testWidgets('Cancel keeps everything', (tester) async {
      final container = await withData(tester);
      await tapText(tester, 'Cancel');
      expect(locationOf(container), Routes.history);
      expect(await store.exerciseHistory.entries(), hasLength(1));
      expect(await settings.loadOnboarding(), completedOnboarding);
    });
  });
}

/// The in-memory store, but delete-all fails with an [Exception], as a
/// database error does. The old programme and session methods only
/// delegate; they go with the old storage in M8's second PR.
final class _FailingDelete implements UserDataStore {
  final _inner = InMemoryUserDataStore();

  @override
  Future<int> startSession({
    required String programmeId,
    required DateTime startedAt,
  }) => _inner.startSession(programmeId: programmeId, startedAt: startedAt);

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
  ExerciseHistoryRepository get exerciseHistory => _inner.exerciseHistory;

  @override
  Future<void> deleteAll() async => throw Exception('disk full');
}
