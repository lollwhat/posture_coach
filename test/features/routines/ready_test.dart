import 'package:coach_core/coach_core.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/routine_repository.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/home/home_screen.dart';
import 'package:posture_coach/features/routines/ready_screen.dart';
import 'package:posture_coach/features/routines/run_controller.dart';
import 'package:posture_coach/features/routines/run_screen.dart';

import '../../support/accessibility.dart';
import '../../support/routine_data.dart';
import '../../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _stepText(int i, String text) =>
    find.descendant(of: _key('ready_step_$i'), matching: find.text(text));

List<String> _ids(Routine routine) => [
  for (final s in routine.steps) s.exerciseId,
];

RoutineRunRequest _runRequest(WidgetTester tester) =>
    tester.widget<RoutineRunScreen>(find.byType(RoutineRunScreen)).request;

/// Moves step [from] to [to] as a finished drag does.
Future<void> _move(WidgetTester tester, int from, int to) async {
  tester.widget<ReorderableListView>(_key('ready_list')).onReorderItem!(
    from,
    to,
  );
  await tester.pumpAndSettle();
}

/// Ready (R7): reorder a routine before it starts.
void main() {
  late InMemoryUserDataStore store;
  setUp(() => store = InMemoryUserDataStore());

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) {
    useScreen(tester, tallScreen);
    return pumpApp(
      tester,
      store: store,
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 10, 9)),
        ...overrides,
      ],
    );
  }

  /// Opens Ready from the builder's Start for [routine].
  Future<void> openFromBuilder(
    WidgetTester tester,
    ProviderContainer container,
    String path,
  ) async {
    routerOf(container).go(path);
    await tester.pumpAndSettle();
    await tapKey(tester, 'builder_primary');
    expect(locationOf(container), Routes.ready);
    expect(find.byType(RoutineReadyScreen), findsOneWidget);
  }

  group('a saved routine', () {
    late Routine routine;
    setUp(() async {
      routine = await storeRoutine(store, 'Physio plan', [
        'wall_slide',
        'split_squat',
      ], at: DateTime(2026, 12, 1));
    });

    testWidgets('Start on Home\'s card opens Ready with the steps in order, '
        '"Save this order" off and no preset note', (tester) async {
      await storeRoutineRun(store, routine, at: DateTime(2026, 12, 8, 7));
      final container = await pump(tester);
      await tapKey(tester, 'routine_card_start');
      expect(locationOf(container), Routes.ready);
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('Physio plan'), findsOneWidget);
      expect(_stepText(0, 'Wall slide'), findsOneWidget);
      expect(_stepText(1, 'Split squat'), findsOneWidget);
      expect(find.text('Then turn side-on'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(_key('ready_save_order')).value,
        isFalse,
      );
      expect(_key('ready_preset_note'), findsNothing);
    });

    testWidgets('a new order runs in that order; with the switch off the '
        'stored routine keeps its order', (tester) async {
      final container = await pump(tester);
      await openFromBuilder(tester, container, Routes.routine(routine.id));
      await _move(tester, 0, 1);
      expect(_stepText(0, 'Split squat'), findsOneWidget);
      expect(_stepText(1, 'Wall slide'), findsOneWidget);
      expect(_stepText(0, '1 × 10 each side'), findsOneWidget);
      expect(_stepText(1, '1 × 10 · 30 s rest'), findsOneWidget);
      // The turn line follows the new order.
      expect(find.text('Then face the phone'), findsOneWidget);

      await tapKey(tester, 'ready_start');
      expect(locationOf(container), Routes.run);
      final request = _runRequest(tester);
      expect(_ids(request.routine), ['split_squat', 'wall_slide']);
      expect(
        [for (final e in request.exercises) e.catalogue.id],
        ['split_squat', 'wall_slide'],
      );
      expect(request.routine.id, routine.id);
      expect(request.presetId, isNull);

      final stored = await store.routines.get(routine.id);
      expect(_ids(stored!), ['wall_slide', 'split_squat']);
    });

    testWidgets('with "Save this order" on, Start writes the new order back '
        'and runs it', (tester) async {
      final container = await pump(tester);
      await openFromBuilder(tester, container, Routes.routine(routine.id));
      await _move(tester, 1, 0);
      await tapKey(tester, 'ready_save_order');
      await tapKey(tester, 'ready_start');
      expect(locationOf(container), Routes.run);
      expect(_ids(_runRequest(tester).routine), ['split_squat', 'wall_slide']);

      final stored = await store.routines.get(routine.id);
      expect(stored!.name, 'Physio plan');
      expect(_ids(stored), ['split_squat', 'wall_slide']);
      expect(await store.routines.list(), hasLength(1));
    });

    testWidgets('dragging a row by its handle reorders it', (tester) async {
      final container = await pump(tester);
      await openFromBuilder(tester, container, Routes.routine(routine.id));
      final handle = find.descendant(
        of: _key('ready_step_0'),
        matching: find.byIcon(Icons.drag_indicator),
      );
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(kLongPressTimeout);
      // Well below the last row, in steps, as a finger moves.
      final below =
          tester.getBottomLeft(_key('ready_step_1')).dy -
          tester.getCenter(handle).dy +
          60;
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(Offset(0, below / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_stepText(0, 'Split squat'), findsOneWidget);
      expect(_stepText(1, 'Wall slide'), findsOneWidget);
    });

    testWidgets('Cancel leaves without running or saving', (tester) async {
      await storeRoutineRun(store, routine, at: DateTime(2026, 12, 8, 7));
      final container = await pump(tester);
      await tapKey(tester, 'routine_card_start');
      await _move(tester, 0, 1);
      await tapKey(tester, 'ready_save_order');
      await tapKey(tester, 'builder_cancel');
      expect(locationOf(container), Routes.home);
      expect(find.byType(HomeScreen), findsOneWidget);
      final stored = await store.routines.get(routine.id);
      expect(_ids(stored!), ['wall_slide', 'split_squat']);
    });

    testWidgets('if the order cannot be saved, it says so and does not '
        'start', (tester) async {
      final container = await pump(
        tester,
        overrides: [
          routineRepositoryProvider.overrideWithValue(
            _FailingSave(store.routines),
          ),
        ],
      );
      await openFromBuilder(tester, container, Routes.routine(routine.id));
      await _move(tester, 0, 1);
      await tapKey(tester, 'ready_save_order');
      await tapKey(tester, 'ready_start');
      expect(
        find.text("The order couldn't be saved. Please try again."),
        findsOneWidget,
      );
      expect(locationOf(container), Routes.ready);
      expect(find.byType(RoutineRunScreen), findsNothing);
      // Start can be tried again.
      expect(
        tester
            .widget<ButtonStyleButton>(
              find.descendant(
                of: _key('ready_start'),
                matching: find.byType(FilledButton),
              ),
            )
            .enabled,
        isTrue,
      );
    });

    testWidgets('with the switch on but the order unchanged, nothing is '
        'saved', (tester) async {
      final container = await pump(
        tester,
        overrides: [
          routineRepositoryProvider.overrideWithValue(
            _FailingSave(store.routines),
          ),
        ],
      );
      await openFromBuilder(tester, container, Routes.routine(routine.id));
      await tapKey(tester, 'ready_save_order');
      await tapKey(tester, 'ready_start');
      // A save would have failed and stopped here.
      expect(locationOf(container), Routes.run);
      expect(_ids(_runRequest(tester).routine), ['wall_slide', 'split_squat']);
    });
  });

  group('a preset (RO-3)', () {
    testWidgets('has no switch, only a note; a new order runs as the '
        'preset and the preset never changes', (tester) async {
      final container = await pump(tester);
      await openFromBuilder(tester, container, Routes.preset('full_routine'));
      expect(_key('ready_save_order'), findsNothing);
      expect(_key('ready_preset_note'), findsOneWidget);
      await _move(tester, 0, 1);
      await tapKey(tester, 'ready_start');

      final request = _runRequest(tester);
      expect(request.presetId, 'full_routine');
      expect(request.routine.isPreset, isTrue);
      expect(_ids(request.routine), ['split_squat', 'wall_slide']);
      expect(await store.routines.list(), isEmpty);

      // Next time the preset starts in its own order.
      routerOf(container).go(Routes.preset('full_routine'));
      await tester.pumpAndSettle();
      await tapKey(tester, 'builder_primary');
      expect(_stepText(0, 'Wall slide'), findsOneWidget);
      expect(_stepText(1, 'Split squat'), findsOneWidget);
    });

    testWidgets('a one-step preset skips Ready and runs at once', (
      tester,
    ) async {
      final container = await pump(tester);
      routerOf(container).go(Routes.preset('upper_body'));
      await tester.pumpAndSettle();
      await tapKey(tester, 'builder_primary');
      expect(locationOf(container), Routes.run);
      expect(find.byType(RoutineReadyScreen), findsNothing);
    });
  });

  testWidgets('without a run request, Ready goes home', (tester) async {
    final container = await pump(tester);
    routerOf(container).go(Routes.ready);
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.home);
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
        await scrollAndTap(tester, _key('builder_primary'));
        await tester.pumpAndSettle();
        expect(find.byType(RoutineReadyScreen), findsOneWidget);
        await expectPageReadable(tester);
        await expectReachable(tester, _key('ready_save_order'));
        await expectReachable(tester, _key('ready_start'));
      });
    }
  });
}

/// The routines, except that a save always fails.
final class _FailingSave implements RoutineRepository {
  _FailingSave(this._inner);

  final RoutineRepository _inner;

  @override
  Future<int> save(Routine routine, DateTime at) =>
      Future.error(StateError('save failed'));

  @override
  Future<List<Routine>> list() => _inner.list();

  @override
  Future<Routine?> get(int id) => _inner.get(id);

  @override
  Future<void> rename(int id, String name, DateTime at) =>
      _inner.rename(id, name, at);

  @override
  Future<void> delete(int id) => _inner.delete(id);
}
