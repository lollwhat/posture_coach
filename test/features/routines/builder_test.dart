import 'package:coach_core/coach_core.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/routines/builder_screen.dart';
import 'package:posture_coach/features/routines/run_screen.dart';

import '../../support/accessibility.dart';
import '../../support/routine_data.dart';
import '../../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

String _textOf(WidgetTester tester, Finder f) => tester.widget<Text>(f).data!;

/// The dialog's Cancel, not the builder's.
Future<void> _tapDialogCancel(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: find.byType(Dialog), matching: find.text('Cancel')),
  );
  await tester.pumpAndSettle();
}

/// The routine builder (R4, `RoutineBuilder.html`).
void main() {
  late InMemoryUserDataStore store;
  setUp(() => store = InMemoryUserDataStore());

  Future<ProviderContainer> pump(WidgetTester tester) {
    useScreen(tester, tallScreen);
    return pumpApp(
      tester,
      store: store,
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 10, 9)),
      ],
    );
  }

  Future<void> addExercise(WidgetTester tester, String id) async {
    await tapKey(tester, 'add_exercise');
    expect(find.text('Add an exercise'), findsOneWidget);
    await tapKey(tester, 'exercise_$id');
  }

  Finder primary() => _key('builder_primary');

  String primaryLabel(WidgetTester tester) => _textOf(
    tester,
    find.descendant(of: primary(), matching: find.byType(Text)),
  );

  bool primaryEnabled(WidgetTester tester) => tester
      .widget<ButtonStyleButton>(
        find.descendant(of: primary(), matching: find.byType(FilledButton)),
      )
      .enabled;

  Finder stepText(int i, String text) =>
      find.descendant(of: _key('step_$i'), matching: find.text(text));

  group('a new routine', () {
    testWidgets('build, then save: Save waits for a name and an exercise; '
        'steps group by camera view with a "Then turn side-on" line; Save '
        'stores it and returns to Home, which lists it', (tester) async {
      final container = await pump(tester);
      await tapKey(tester, 'new_routine');
      expect(find.text('New routine'), findsOneWidget);
      expect(primaryLabel(tester), 'Save routine');
      expect(primaryEnabled(tester), isFalse);
      expect(
        _textOf(tester, _key('builder_hint')),
        'Add the exercises of your plan',
      );

      await addExercise(tester, 'wall_slide');
      expect(locationOf(container), Routes.newRoutine);
      expect(stepText(0, 'Wall slide'), findsOneWidget);
      // The catalogue default dose (D52).
      expect(stepText(0, '1 × 10'), findsOneWidget);
      expect(find.text('Facing the phone'), findsOneWidget);
      expect(primaryEnabled(tester), isFalse);
      expect(
        _textOf(tester, _key('builder_hint')),
        'Name your routine to save it',
      );

      await addExercise(tester, 'split_squat');
      expect(stepText(1, 'Split squat'), findsOneWidget);
      expect(stepText(1, '1 × 10 each side · 30 s rest'), findsOneWidget);
      expect(find.text('Then turn side-on'), findsOneWidget);
      expect(_textOf(tester, _key('builder_size')), '2 exercises · 2 sets');

      await addExercise(tester, 'wall_slide');
      expect(find.text('Then face the phone'), findsOneWidget);

      await tester.enterText(_key('routine_name'), '  Physio plan  ');
      await tester.pumpAndSettle();
      expect(primaryEnabled(tester), isTrue);
      await tapKey(tester, 'builder_primary');

      expect(locationOf(container), Routes.home);
      final saved = await store.routines.list();
      expect(saved, hasLength(1));
      expect(saved.single.name, 'Physio plan');
      expect(
        [for (final s in saved.single.steps) s.exerciseId],
        ['wall_slide', 'split_squat', 'wall_slide'],
      );
      expect(_key('routine_${saved.single.id}'), findsOneWidget);
    });

    testWidgets('Close in pick mode adds nothing', (tester) async {
      await pump(tester);
      await tapKey(tester, 'new_routine');
      await tapKey(tester, 'add_exercise');
      await tapKey(tester, 'pick_close');
      expect(_key('step_0'), findsNothing);
    });

    testWidgets('Cancel with nothing changed leaves at once; with changes it '
        'asks first', (tester) async {
      final container = await pump(tester);
      await tapKey(tester, 'new_routine');
      await tapKey(tester, 'builder_cancel');
      expect(locationOf(container), Routes.home);

      await tapKey(tester, 'new_routine');
      await addExercise(tester, 'wall_slide');
      await tapKey(tester, 'builder_cancel');
      expect(find.text('Discard your changes?'), findsOneWidget);
      await _tapDialogCancel(tester);
      expect(locationOf(container), Routes.newRoutine);
      expect(_key('step_0'), findsOneWidget);

      await tapKey(tester, 'builder_cancel');
      await tapText(tester, 'Discard changes');
      expect(locationOf(container), Routes.home);
      expect(await store.routines.list(), isEmpty);
    });

    testWidgets('Add exercise stops at ${Routine.maxSteps} steps', (
      tester,
    ) async {
      final routine = await storeRoutine(
        store,
        'Long',
        List.filled(Routine.maxSteps, 'wall_slide'),
        at: DateTime(2026, 12, 1),
      );
      await pump(tester);
      await tapKey(tester, 'routine_${routine.id}');
      final add = tester.widget<OutlinedButton>(_key('add_exercise'));
      expect(add.onPressed, isNull);
      expect(
        find.text('A routine has up to ${Routine.maxSteps} exercises'),
        findsOneWidget,
      );
    });
  });

  group('the dose sheet', () {
    testWidgets('changes a step\'s dose within D52\'s limits, and Remove '
        'from routine removes it', (tester) async {
      await pump(tester);
      await tapKey(tester, 'new_routine');
      await addExercise(tester, 'wall_slide');
      await addExercise(tester, 'split_squat');

      await tapKey(tester, 'step_0');
      expect(find.text('Wall slide dose'), findsOneWidget);
      // Ten taps on More sets stop at the limit.
      for (var i = 0; i < 10; i++) {
        await tester.tap(find.byTooltip('More sets'));
        await tester.pump();
      }
      final more = find.ancestor(
        of: find.byTooltip('More sets'),
        matching: find.byType(IconButton),
      );
      expect(tester.widget<IconButton>(more.first).onPressed, isNull);
      // And reps at their upper limit.
      for (var i = 0; i < 30; i++) {
        await tester.tap(find.byTooltip('More reps'));
        await tester.pump();
      }
      await tapText(tester, 'Done');
      expect(
        stepText(
          0,
          '${DoseLimits.maxSets} × ${DoseLimits.maxReps} · 30 s rest',
        ),
        findsOneWidget,
      );

      // Dismissed without Done: nothing changes.
      await tapKey(tester, 'step_1');
      expect(find.text('Rest before this exercise'), findsOneWidget);
      await tester.tap(find.byTooltip('More sets'));
      await tester.pump();
      expect(
        find.text('Rest before this exercise and between sets'),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(stepText(1, '1 × 10 each side · 30 s rest'), findsOneWidget);

      await tapKey(tester, 'step_0');
      await tapKey(tester, 'dose_remove');
      expect(find.text('Wall slide'), findsNothing);
      expect(stepText(0, 'Split squat'), findsOneWidget);
      expect(_key('step_1'), findsNothing);
    });
  });

  group('a saved routine', () {
    late Routine routine;
    setUp(() async {
      routine = await storeRoutine(store, 'Physio plan', [
        'wall_slide',
        'split_squat',
      ], at: DateTime(2026, 12, 1));
    });

    testWidgets('opens with Start; a change turns it into Save routine, '
        'which stores the change under the same id', (tester) async {
      final container = await pump(tester);
      await tapKey(tester, 'routine_${routine.id}');
      expect(find.text('Edit routine'), findsOneWidget);
      expect(primaryLabel(tester), 'Start');

      await tapKey(tester, 'step_1');
      await tester.tap(find.byTooltip('More sets'));
      await tester.pump();
      await tapText(tester, 'Done');
      expect(primaryLabel(tester), 'Save routine');

      // Changing it back is not a change.
      await tapKey(tester, 'step_1');
      await tester.tap(find.byTooltip('Fewer sets'));
      await tester.pump();
      await tapText(tester, 'Done');
      expect(primaryLabel(tester), 'Start');

      await tester.enterText(_key('routine_name'), 'Physio plan, evening');
      await tester.pumpAndSettle();
      await tapKey(tester, 'builder_primary');
      expect(locationOf(container), Routes.home);
      final saved = await store.routines.get(routine.id);
      expect(saved!.name, 'Physio plan, evening');
      expect(await store.routines.list(), hasLength(1));
    });

    testWidgets('Start runs the stored routine, through Ready (R7), from its '
        'first change-over (R3)', (tester) async {
      final container = await pump(tester);
      await tapKey(tester, 'routine_${routine.id}');
      await tapKey(tester, 'builder_primary');
      expect(locationOf(container), Routes.ready);
      await tapKey(tester, 'ready_start');
      expect(locationOf(container), Routes.run);
      final request = tester
          .widget<RoutineRunScreen>(find.byType(RoutineRunScreen))
          .request;
      expect(request.routine.id, routine.id);
      expect(request.presetId, isNull);
      expect(find.text('Exercise 1 of 2'), findsOneWidget);
    });

    testWidgets('reordering moves a step and its "Then turn" line follows '
        'the camera views', (tester) async {
      await pump(tester);
      await tapKey(tester, 'routine_${routine.id}');
      expect(find.text('Facing the phone'), findsOneWidget);
      expect(find.text('Then turn side-on'), findsOneWidget);
      final list = tester.widget<ReorderableListView>(
        find.byType(ReorderableListView),
      );
      list.onReorderItem!(0, 1);
      await tester.pumpAndSettle();
      expect(stepText(0, 'Split squat'), findsOneWidget);
      expect(stepText(1, 'Wall slide'), findsOneWidget);
      expect(find.text('Side-on to the phone'), findsOneWidget);
      expect(find.text('Then face the phone'), findsOneWidget);
      expect(primaryLabel(tester), 'Save routine');
      await tapKey(tester, 'builder_primary');
      final saved = await store.routines.get(routine.id);
      expect(
        [for (final s in saved!.steps) s.exerciseId],
        ['split_squat', 'wall_slide'],
      );
    });

    testWidgets('dragging a row by its handle reorders it', (tester) async {
      await pump(tester);
      await tapKey(tester, 'routine_${routine.id}');
      final handle = find.descendant(
        of: _key('step_0'),
        matching: find.byIcon(Icons.drag_indicator),
      );
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(kLongPressTimeout);
      // Below the second row, in steps, as a finger moves.
      final below =
          tester.getBottomLeft(_key('step_1')).dy -
          tester.getCenter(handle).dy +
          20;
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(Offset(0, below / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(stepText(0, 'Split squat'), findsOneWidget);
      expect(stepText(1, 'Wall slide'), findsOneWidget);
    });

    testWidgets('Delete asks first; Cancel keeps it, Delete routine removes '
        'it and goes home, keeping its runs', (tester) async {
      await storeRoutineRun(store, routine, at: DateTime(2026, 12, 9, 7));
      final container = await pump(tester);
      await tapKey(tester, 'routine_${routine.id}');
      await tapKey(tester, 'builder_delete');
      expect(find.text('Delete this routine?'), findsOneWidget);
      await _tapDialogCancel(tester);
      expect(await store.routines.get(routine.id), isNotNull);

      await tapKey(tester, 'builder_delete');
      await tapText(tester, 'Delete routine');
      expect(locationOf(container), Routes.home);
      expect(await store.routines.get(routine.id), isNull);
      expect(_key('routine_${routine.id}'), findsNothing);
      final runs = await store.routineRuns.runs();
      expect(runs.single.routineName, 'Physio plan');
    });

    testWidgets('a routine id that is not stored goes home', (tester) async {
      final container = await pump(tester);
      routerOf(container).go(Routes.routine(999));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.home);
      expect(find.byType(RoutineBuilderScreen), findsNothing);
    });

    testWidgets('a stored routine naming an exercise no longer in the '
        'library goes home', (tester) async {
      final gone = await storeRoutine(store, 'Old plan', [
        'no_such_exercise',
      ], at: DateTime(2026, 12, 8));
      final container = await pump(tester);
      routerOf(container).go(Routes.routine(gone.id));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.home);
      expect(find.byType(RoutineBuilderScreen), findsNothing);
    });
  });

  group('a preset (RO-3)', () {
    testWidgets('opens under its own name with Start, which runs the preset '
        'as a preset', (tester) async {
      final container = await pump(tester);
      // The card's pencil opens the builder; the card itself starts (D62).
      await tapKey(tester, 'preset_edit_full_routine');
      expect(find.text('Preset'), findsOneWidget);
      expect(
        tester.widget<TextField>(_key('routine_name')).controller!.text,
        'Full routine',
      );
      expect(primaryLabel(tester), 'Start');
      expect(
        _textOf(tester, _key('builder_hint')),
        'Change anything to save your own copy',
      );
      expect(_key('builder_delete'), findsNothing);
      await tapKey(tester, 'builder_primary');
      expect(locationOf(container), Routes.ready);
      await tapKey(tester, 'ready_start');
      expect(locationOf(container), Routes.run);
      final request = tester
          .widget<RoutineRunScreen>(find.byType(RoutineRunScreen))
          .request;
      expect(request.presetId, 'full_routine');
      expect(request.routine.isPreset, isTrue);
    });

    testWidgets('a change saves a copy of the user\'s own, named "(copy)"; '
        'the preset stays as it was', (tester) async {
      final container = await pump(tester);
      await tapKey(tester, 'preset_edit_upper_body');
      await tapKey(tester, 'step_0');
      await tester.tap(find.byTooltip('More reps'));
      await tester.pump();
      await tapText(tester, 'Done');
      expect(primaryLabel(tester), 'Save routine');
      await tapKey(tester, 'builder_primary');

      expect(locationOf(container), Routes.home);
      final saved = (await store.routines.list()).single;
      expect(saved.name, 'Upper body (copy)');
      expect(saved.isPreset, isFalse);
      expect(saved.steps.single.dose.reps, 11);
      expect(_key('routine_${saved.id}'), findsOneWidget);

      // The preset itself is unchanged.
      await tapKey(tester, 'preset_edit_upper_body');
      expect(find.text('2 × 10 · 30 s rest'), findsOneWidget);
    });

    testWidgets('a second copy of the same preset gets a name of its own, '
        '"(copy 2)" (D62)', (tester) async {
      await pump(tester);
      for (final reps in [11, 12]) {
        await tapKey(tester, 'preset_edit_upper_body');
        await tapKey(tester, 'step_0');
        for (var i = 10; i < reps; i++) {
          await tester.tap(find.byTooltip('More reps'));
          await tester.pump();
        }
        await tapText(tester, 'Done');
        await tapKey(tester, 'builder_primary');
      }
      final names = {
        for (final r in await store.routines.list()) r.name: r.steps,
      };
      expect(
        names.keys,
        unorderedEquals(['Upper body (copy)', 'Upper body (copy 2)']),
      );
      expect(names['Upper body (copy 2)']!.single.dose.reps, 12);
    });

    testWidgets('a copy renamed by the user keeps the name typed', (
      tester,
    ) async {
      await storeRoutine(store, 'Upper body (copy)', [
        'wall_slide',
      ], at: DateTime(2026, 12, 1));
      await pump(tester);
      await tapKey(tester, 'preset_edit_upper_body');
      await tester.enterText(_key('routine_name'), 'Mornings');
      await tester.pump();
      await tapKey(tester, 'builder_primary');
      final names = [for (final r in await store.routines.list()) r.name];
      expect(names, unorderedEquals(['Upper body (copy)', 'Mornings']));
    });

    testWidgets('an unknown preset id goes home', (tester) async {
      final container = await pump(tester);
      routerOf(container).go(Routes.preset('no_such_preset'));
      await tester.pumpAndSettle();
      expect(locationOf(container), Routes.home);
    });
  });

  group('layout at 390 × 844 (D54)', () {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('a three-step routine never clips or overflows at text '
          'scale $scale', (tester) async {
        final routine = await storeRoutine(store, 'Physio plan, morning', [
          'wall_slide',
          'split_squat',
          'wall_slide',
        ], at: DateTime(2026, 12, 1));
        useScreen(tester, const Size(390, 844), textScale: scale);
        final container = await pumpApp(tester, store: store);
        routerOf(container).go(Routes.routine(routine.id));
        await tester.pumpAndSettle();
        expect(find.byType(RoutineBuilderScreen), findsOneWidget);
        await expectPageReadable(tester);
        await expectReachable(tester, _key('add_exercise'));
        await expectReachable(tester, primary());
      });
    }
  });
}
