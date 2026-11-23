import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/dev_tools.dart';
import 'package:posture_coach/features/programme/programme_screen.dart';

ProgrammeExercise _exercise(
  String id, {
  int sets = 2,
  int? reps,
  int? holdSeconds,
  bool perSide = false,
  List<String> reasons = const ['Because you said so.'],
}) => ProgrammeExercise(
  exerciseId: id,
  name: 'Name of $id',
  block: ExerciseBlock.strengthening,
  sets: sets,
  reps: reps,
  holdSeconds: holdSeconds,
  perSide: perSide,
  reasons: reasons,
  estimatedSeconds: 90,
);

Future<void> _pump(
  WidgetTester tester,
  Programme programme, {
  void Function(BuildContext, ProgrammeExercise)? onStart,
}) => tester.pumpWidget(
  ProviderScope(
    overrides: [devToolsEnabledProvider.overrideWithValue(false)],
    child: MaterialApp(
      home: ProgrammeScreen(
        programme: programme,
        onStartExercise: onStart ?? (_, _) {},
      ),
    ),
  ),
);

void main() {
  test('dosageText', () {
    expect(dosageText(_exercise('a', reps: 8)), '2 × 8 reps');
    expect(dosageText(_exercise('a', sets: 1, reps: 1)), '1 × 1 rep');
    expect(
      dosageText(_exercise('a', reps: 8, perSide: true)),
      '2 × 8 reps each side',
    );
    expect(
      dosageText(_exercise('a', sets: 3, holdSeconds: 20)),
      '3 × 20 second hold',
    );
  });

  testWidgets('shows every exercise with dosage and all its reasons, and '
      'starts the one tapped (RE-2)', (tester) async {
    final started = <String>[];
    await _pump(
      tester,
      Programme(
        ruleTableVersion: 'v',
        sessionSeconds: 600,
        exercises: [
          _exercise(
            'one',
            reps: 8,
            reasons: ['Because you said A.', 'Because you said B.'],
          ),
          _exercise('two', holdSeconds: 20, perSide: true),
        ],
      ),
      onStart: (_, e) => started.add(e.exerciseId),
    );
    expect(find.text('Name of one'), findsOneWidget);
    expect(find.text('2 × 8 reps'), findsOneWidget);
    expect(find.text('Because you said A.'), findsOneWidget);
    expect(find.text('Because you said B.'), findsOneWidget);
    expect(find.text('Name of two'), findsOneWidget);
    expect(find.text('2 × 20 second hold each side'), findsOneWidget);
    expect(find.textContaining('About 3 minutes'), findsOneWidget);
    expect(find.textContaining('not a diagnosis or treatment'), findsOneWidget);
    expect(find.textContaining('left out'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Start').last);
    expect(started, ['two']);
  });

  test('mainActionText (D28)', () {
    final e = _exercise('a', reps: 8);
    expect(mainActionText(DoSet(e, 1), started: false), 'Start Name of a');
    expect(
      mainActionText(DoSet(e, 1), started: true),
      'Next exercise: Name of a',
    );
    expect(
      mainActionText(DoSet(e, 2), started: true, attempts: 1),
      'Start set 2 of 2: Name of a',
    );
    // A set whose other side was skipped (D29) does not count, but the
    // exercise is not new either.
    expect(
      mainActionText(DoSet(e, 1), started: true, attempts: 1),
      'Start set 1 of 2: Name of a',
    );
    expect(
      mainActionText(const FinishSession(), started: true),
      'Finish session',
    );
  });

  testWidgets('the main action starts the exercise it names, and finishes '
      'the session when everything is done (D28)', (tester) async {
    final one = _exercise('one', reps: 8);
    final two = _exercise('two', reps: 8);
    final programme = Programme(
      ruleTableVersion: 'v',
      sessionSeconds: 600,
      exercises: [one, two],
    );
    final started = <String>[];
    var finished = 0;
    Future<void> pump(NextStep next) => tester.pumpWidget(
      ProviderScope(
        overrides: [devToolsEnabledProvider.overrideWithValue(false)],
        child: MaterialApp(
          home: ProgrammeScreen(
            programme: programme,
            next: next,
            onStartExercise: (_, e) => started.add(e.exerciseId),
            onFinishSession: () => finished++,
          ),
        ),
      ),
    );
    await pump(DoSet(two, 1));
    await tester.tap(find.byKey(const ValueKey('main_action')));
    expect(started, ['two']);
    await pump(const FinishSession());
    expect(find.text('Finish session'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('main_action')));
    expect(finished, 1);
  });

  testWidgets('says when exercises were left out', (tester) async {
    await _pump(
      tester,
      Programme(
        ruleTableVersion: 'v',
        sessionSeconds: 600,
        exercises: [_exercise('one', reps: 8)],
        omittedForTime: ['x'],
        omittedWithoutCoaching: ['y'],
      ),
    );
    expect(find.textContaining('to fit the time'), findsOneWidget);
    expect(find.textContaining("can't coach them yet"), findsOneWidget);
  });

  testWidgets('an empty programme says so and offers nothing to start', (
    tester,
  ) async {
    await _pump(
      tester,
      Programme(
        ruleTableVersion: 'v',
        sessionSeconds: 600,
        exercises: const [],
        omittedWithoutCoaching: ['y'],
      ),
    );
    expect(find.textContaining('nothing to show'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
    expect(find.byKey(const ValueKey('main_action')), findsNothing);
  });
}
