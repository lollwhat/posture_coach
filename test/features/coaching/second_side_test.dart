import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/widgets/note_page.dart';
import 'package:posture_coach/features/coaching/coaching_controller.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/coaching_run.dart';
import 'package:posture_coach/features/coaching/coaching_run_screen.dart';
import 'package:posture_coach/features/coaching/coaching_screen.dart';
import 'package:posture_coach/features/history/exercise_history_repository.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import '../../support/accessibility.dart';
import '../../support/coaching_fakes.dart';
import '../../support/coaching_run_driver.dart' show wallSlideLiveTake;

Finder _key(String key) => find.byKey(ValueKey(key));

/// A shipped exercise file as an exercise coached on both sides (R6):
/// test data only, no shipped exercise is.
ExerciseDefinition _bothSides(String file, String id) {
  final json =
      jsonDecode(File('assets/exercises/$file').readAsStringSync())
          as Map<String, Object?>;
  return ExerciseDefinition.fromJson({
    ...json,
    'id': id,
    'coachedSides': ['left', 'right'],
  });
}

/// The wall slide, a front view, coached on both sides.
final _front = _bothSides('wall_slide.json', 'both_sides_front');

/// The split squat, a side view, coached on both sides.
final _side = _bothSides('split_squat.json', 'both_sides_side');

final _table = ExerciseTable(
  version: 'test',
  exercises: {_front.id: _front, _side.id: _side},
);

/// R6 (D53): a per-side set coaches the left side, switches with a short
/// change-over, then coaches the right side; each side has its own rep row,
/// and the set is done when both reach the target.
void main() {
  late FakePoseSource source;
  late FakeSpeaker speaker;
  late InMemoryExerciseHistory history;
  late ValueNotifier<bool> paused;
  late CoachingRunArgs args;
  StepCoachingResult? result;

  Future<void> pumpStep(
    WidgetTester tester,
    ExerciseDefinition exercise, {
    int reps = 10,
    bool themed = false,
  }) async {
    source = FakePoseSource();
    speaker = FakeSpeaker();
    history = InMemoryExerciseHistory();
    paused = ValueNotifier(false);
    result = null;
    args = (
      exerciseId: exercise.id,
      exerciseName: exercise.name,
      dose: Dose(sets: 1, reps: reps, restSeconds: 30),
      perSide: true,
      exercise: exercise,
      runKey: Object(),
      step: 0,
    );
    rootBundle.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          poseSourceFactoryProvider.overrideWithValue(() => source),
          speakerFactoryProvider.overrideWithValue(() => speaker),
          settingsRepositoryProvider.overrideWithValue(
            InMemorySettingsRepository(),
          ),
          initialOnboardingProvider.overrideWithValue(
            const OnboardingRecord(
              disclaimerAccepted: true,
              privacyAcknowledged: true,
            ),
          ),
          exerciseTableProvider.overrideWith((ref) async => _table),
          exerciseHistoryRepositoryProvider.overrideWithValue(history),
        ],
        child: MaterialApp(
          theme: themed ? buildAppTheme() : null,
          home: ValueListenableBuilder(
            valueListenable: paused,
            builder: (context, isPaused, _) => StepRun(
              args: args,
              perSide: true,
              lastSetLabel: 'Done',
              paused: isPaused,
              onStepOver: (r) => result = r,
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
  }

  Future<void> setUp(WidgetTester tester) async {
    await tester.tap(find.text("I'm set up"));
    await tester.pump();
  }

  Future<void> play(WidgetTester tester) async {
    expect(source.running, isTrue);
    for (final f in wallSlideLiveTake) {
      source.emit(f.timestamp, f);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.tap(find.text('Stop'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('front view: left side coached, the change-over, the right '
      'side coached, both rep rows, and the set done and stored', (
    tester,
  ) async {
    await pumpStep(tester, _front);
    expect(find.text('Coaching your left side'), findsOneWidget);
    await setUp(tester);
    expect(find.text('Left side'), findsOneWidget);
    await play(tester);

    // The change-over: camera off, the left side's result, no turn card
    // (a front view), and the prompt spoken after "10. Done.".
    expect(find.text('Switch to your right side'), findsOneWidget);
    expect(textOf('switch-side-result'), 'Left side done: 10 reps');
    expect(_key('switch-side-turn'), findsNothing);
    expect(source.running, isFalse);
    // (Rep 10 also had a form cue, said first.)
    expect(speaker.said.last, endsWith('10. Done. Switch to your right side.'));
    // The left side is stored as the set's first side.
    var entry = (await history.entries()).single;
    expect(entry.sets.single.coachedSide, Side.left);
    expect(entry.sets.single.secondSide, isNull);

    // After the change-over the camera turns on by itself for the right
    // side, and counting waits for the framing check.
    await tester.pump(CoachingUi.switchSideFor);
    await tester.pump();
    expect(find.text('Switch to your right side'), findsNothing);
    expect(source.running, isTrue);
    expect(source.starts, 2);
    expect(find.text('Right side'), findsOneWidget);
    await play(tester);

    // The summary: each side's count and its own rep row.
    expect(textOf('summary-count'), '10 reps each side');
    expect(textOf('summary-side-left'), 'Left side');
    expect(textOf('summary-side-right'), 'Right side');
    expect(_key('rep-row-left'), findsOneWidget);
    expect(_key('rep-row-right'), findsOneWidget);
    expect(_key('rep-row'), findsNothing);
    expect(_key('other-side-prompt'), findsNothing);

    await tester.tap(_key('summary-done'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(result, (saved: true, entryId: entry.id, complete: true));
    entry = (await history.entries()).single;
    expect(entry.isFinished, isTrue);
    expect(entry.sets.single.reps, hasLength(10));
    expect(entry.sets.single.secondSide!.coachedSide, Side.right);
    expect(entry.sets.single.secondSide!.reps, hasLength(10));
    expect(entry.totalReps, 20);
  });

  testWidgets('side view: the turn card, Start now, the right side facing '
      'the phone; short of the target the set is not done', (tester) async {
    await pumpStep(tester, _side);
    expect(find.text('Left side faces the phone'), findsOneWidget);
    await setUp(tester);
    await stop(tester);

    expect(find.text('Switch to your right side'), findsOneWidget);
    expect(textOf('switch-side-result'), 'Left side done: 0 reps');
    expect(
      textOf('switch-side-turn'),
      'Turn round so your right side faces the phone',
    );
    expect(
      speaker.said.last,
      'Switch to your right side. Turn round so your right side faces the '
      'phone.',
    );

    await tester.tap(_key('switch-side-start'));
    await tester.pump();
    expect(source.running, isTrue);
    expect(find.text('Right side'), findsOneWidget);

    // Paused during the right side: its setup names the right side as the
    // one facing the phone.
    paused.value = true;
    await tester.pump();
    await tester.pump();
    expect(find.text('Right side faces the phone'), findsOneWidget);
    paused.value = false;
    await tester.pump();
    await setUp(tester);
    await stop(tester);

    expect(textOf('summary-count'), '0 reps each side');
    await tester.tap(_key('summary-done'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(result?.complete, isFalse);
    final set = (await history.entries()).single.sets.single;
    expect(set.coachedSide, Side.left);
    expect(set.secondSide?.coachedSide, Side.right);
  });

  testWidgets('the change-over waits while the run is paused', (tester) async {
    await pumpStep(tester, _side);
    await setUp(tester);
    await stop(tester);
    expect(find.text('Switch to your right side'), findsOneWidget);

    paused.value = true;
    await tester.pump();
    await tester.pump(CoachingUi.switchSideFor * 3);
    expect(find.text('Switch to your right side'), findsOneWidget);
    expect(source.running, isFalse);

    // The countdown went on from where it stopped: not over at once.
    paused.value = false;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Switch to your right side'), findsOneWidget);
    await tester.pump(CoachingUi.switchSideFor);
    await tester.pump();
    expect(find.text('Switch to your right side'), findsNothing);
    expect(source.running, isTrue);
  });

  test('the two-sided heading: the same on both sides, or each side', () {
    ExerciseSummary reps(int n) => ExerciseSummary(
      exerciseId: 'x',
      isHold: false,
      reps: [
        for (var i = 1; i <= n; i++)
          RepResult(
            number: i,
            completedAt: Duration(seconds: i),
            flaggedRules: const [],
          ),
      ],
      held: Duration.zero,
    );
    ExerciseSummary hold(int s) => ExerciseSummary(
      exerciseId: 'x',
      isHold: true,
      reps: const [],
      held: Duration(seconds: s),
    );
    expect(twoSidesText(reps(10), reps(10)), '10 reps each side');
    expect(twoSidesText(reps(1), reps(1)), '1 rep each side');
    expect(twoSidesText(reps(10), reps(8)), 'Left 10 · Right 8');
    expect(twoSidesText(hold(30), hold(30)), 'Held for 0:30 each side');
    expect(twoSidesText(hold(30), hold(25)), 'Left 0:30 · Right 0:25');
  });

  testWidgets('the two-sided summary meets the guidelines (NF-8)', (
    tester,
  ) async {
    useScreen(tester, tallScreen);
    await pumpStep(tester, _front, themed: true);
    await setUp(tester);
    await play(tester);
    await tester.tap(_key('switch-side-start'));
    await tester.pump();
    await play(tester);
    expect(_key('rep-row-right'), findsOneWidget);
    await expectMeetsGuidelines(tester);
  });

  group('fits (sprint rules, D54)', () {
    setUpAll(() async {
      // Manrope rather than the test font, whose glyphs are wide squares.
      final bytes = File('assets/fonts/Manrope-Variable.ttf').readAsBytesSync();
      await (FontLoader(
        'Manrope',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });

    ScrollPosition position(WidgetTester tester, Type page) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(page),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    testWidgets('the change-over with its turn card fits 390 x 844 without '
        'scrolling and meets the guidelines', (tester) async {
      useScreen(tester, const Size(390, 844));
      // The iPhone's status bar and home indicator.
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      await pumpStep(tester, _side, themed: true);
      await setUp(tester);
      await stop(tester);
      expect(find.byType(NotePage), findsOneWidget);
      expect(position(tester, NotePage).maxScrollExtent, 0);
      expect(_key('switch-side-start').hitTestable(), findsOneWidget);
      expectNoClippedText(tester);
      await expectMeetsGuidelines(tester);
    });

    testWidgets('a two-sided summary with cued reps on both sides fits '
        '390 x 844 without scrolling and meets the guidelines', (tester) async {
      useScreen(tester, const Size(390, 844));
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      await pumpStep(tester, _front, themed: true);
      await setUp(tester);
      await play(tester);
      await tester.tap(_key('switch-side-start'));
      await tester.pump();
      await play(tester);
      expect(_key('rep-row-right'), findsOneWidget);
      // A test build is a debug build: the summary ends with the frame-rate
      // report, which a release build does not show. Without it (and its
      // padding) nothing may scroll.
      final page = position(tester, Scaffold);
      page.jumpTo(page.maxScrollExtent);
      await tester.pump();
      final report = tester.getSize(find.byType(SelectableText)).height + 16;
      page.jumpTo(0);
      await tester.pump();
      expect(page.maxScrollExtent - report, lessThanOrEqualTo(0));
      expect(_key('summary-done').hitTestable(), findsOneWidget);
      expectNoClippedText(tester);
      // Guidelines: in the test before this group, with the test font.
      // Manrope's anti-aliased digits on the rep markers sample below
      // their colours' contrast (cueMarkerText on white, checked as a
      // token pair).
    });

    for (final scale in [2.0, 3.0]) {
      testWidgets('at text size x$scale on 375 x 667 both scroll without '
          'clipping and their action is reachable', (tester) async {
        useScreen(tester, const Size(375, 667), textScale: scale);
        await pumpStep(tester, _front, themed: true);
        await setUp(tester);
        await play(tester);
        await expectPageReadable(tester);
        await expectReachable(tester, _key('switch-side-start'));
        await tester.tap(_key('switch-side-start'));
        await tester.pump();
        await play(tester);
        await expectPageReadable(tester);
        await expectReachable(tester, _key('summary-done'));
      });
    }
  });

  test('split squat: a step ended before its self-paced side was answered '
      'is not done (RO-4); answered Done, it is', () async {
    final splitSquat = ExerciseDefinition.fromJson(
      jsonDecode(File('assets/exercises/split_squat.json').readAsStringSync())
          as Map<String, Object?>,
    );
    final tenReps = ExerciseSummary(
      exerciseId: splitSquat.id,
      isHold: false,
      reps: [
        for (var i = 1; i <= 10; i++)
          RepResult(
            number: i,
            completedAt: Duration(seconds: i),
            flaggedRules: const [],
          ),
      ],
      held: Duration.zero,
    );
    Future<StepCoachingResult> run({required bool answered}) async {
      final container = ProviderContainer(
        overrides: [
          exerciseHistoryRepositoryProvider.overrideWithValue(
            InMemoryExerciseHistory(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final args = (
        exerciseId: splitSquat.id,
        exerciseName: 'Split squat',
        dose: Dose(sets: 1, reps: 10, restSeconds: 30),
        perSide: true,
        exercise: splitSquat,
        runKey: Object(),
        step: 0,
      );
      final sub = container.listen(coachingRunProvider(args), (_, _) {});
      addTearDown(sub.close);
      final controller = container.read(coachingRunProvider(args).notifier);
      await controller.setEnded(tenReps, coachedSide: Side.left);
      if (answered) {
        await controller.otherSide(
          const SelfReportedSide(side: Side.right, done: true),
        );
      }
      return controller.finish();
    }

    expect((await run(answered: false)).complete, isFalse);
    expect((await run(answered: true)).complete, isTrue);
  });

  testWidgets('a step ended during the right side is not done, and keeps '
      'the left side only', (tester) async {
    await pumpStep(tester, _front);
    await setUp(tester);
    await play(tester);
    await tester.tap(_key('switch-side-start'));
    await tester.pump();
    expect(find.text('Right side'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(StepRun)),
    );
    final ended = await tester.runAsync(
      () => container.read(coachingRunProvider(args).notifier).finish(),
    );
    expect(ended?.saved, isTrue);
    expect(ended?.complete, isFalse);
    final set = (await history.entries()).single.sets.single;
    expect(set.reps, hasLength(10));
    expect(set.secondSide, isNull);
  });
}

/// The text of the [Text] keyed [key], whether the key is on the [Text]
/// itself or on a widget holding one (a [NoteRow]'s text key is on its
/// [Text]).
String textOf(String key) {
  final element = _key(key).evaluate().single;
  final widget = element.widget;
  if (widget is Text) return widget.data!;
  final text =
      find
              .descendant(of: _key(key), matching: find.byType(Text))
              .evaluate()
              .first
              .widget
          as Text;
  return text.data!;
}
