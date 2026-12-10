/// Drives a coaching run through the whole app (M9): opens an exercise
/// from home, starts it, plays the recorded wall slide take, rests and
/// starts the next set.
library;

import 'dart:async';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/coaching/run_countdown.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/exercise/exercise_screen.dart';
import 'package:posture_coach/features/exercises/library.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/routines/run_change_over.dart';
import 'package:posture_coach/features/routines/run_controller.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

import 'coaching_fakes.dart';
import 'test_content.dart';

PoseFrame _at(PoseFrame f, Duration t) => PoseFrame(
  timestamp: t,
  imageWidth: f.imageWidth,
  imageHeight: f.imageHeight,
  landmarks: f.landmarks,
);

final _wallSlide = PoseFixture.decode(
  File(
    'packages/coach_core/test/fixtures/recorded/'
    'wall_slide_front_v1_front_developer_20261128T085543Z.json',
  ).readAsStringSync(),
);

/// Standing still until "Start", then the recorded wall slide take (11
/// reps; the catalogue's 10 end the set). Reps 7, 8 and 9 have the uneven
/// elbow cue (recorded_wall_slide_28nov_test).
final List<PoseFrame> wallSlideLiveTake = () {
  const leadIn = Duration(milliseconds: 1500);
  return [
    for (var ms = 0; ms < leadIn.inMilliseconds; ms += 40)
      _at(_wallSlide.frames.first, Duration(milliseconds: ms)),
    for (final f in _wallSlide.frames) _at(f, f.timestamp + leadIn),
  ];
}();

/// The app with fake camera sources and speech, for coaching runs.
class CoachingRunDriver {
  CoachingRunDriver(this.tester);

  final WidgetTester tester;

  /// The camera source of the latest set: the app makes a new one for each.
  FakePoseSource source = FakePoseSource();

  /// Every camera source made, in order.
  final sources = <FakePoseSource>[];

  final speaker = FakeSpeaker();

  late ProviderContainer container;

  /// Onboarded app on the exercise screen of [exerciseId], opened from
  /// home, with the dose's [sets] set in the dose sheet when not the
  /// catalogue's 1 (D52).
  Future<ProviderContainer> openExercise({
    OnboardingRecord onboarding = completedOnboarding,
    String exerciseId = 'wall_slide',
    int sets = 1,
    UserDataStore? store,
    SettingsRepository? settings,
    List<Override> overrides = const [],
  }) async {
    rootBundle.clear();
    container = await pumpApp(
      tester,
      onboarding: onboarding,
      store: store,
      settings: settings,
      overrides: [
        ...overrides,
        poseSourceFactoryProvider.overrideWithValue(() {
          source = FakePoseSource();
          sources.add(source);
          return source;
        }),
        speakerFactoryProvider.overrideWithValue(() => speaker),
      ],
    );
    await openExerciseFromLibrary(tester, exerciseId: exerciseId);
    expect(find.byType(ExerciseScreen), findsOneWidget);
    if (sets != 1) await setSets(tester, sets);
    return container;
  }

  /// Onboarded app running a routine of [ids] (R3), each at its catalogue
  /// dose with [sets] sets, opened on the run route as Home will open it.
  /// Stops at the first change-over.
  Future<ProviderContainer> openRoutine(
    List<String> ids, {
    int sets = 1,
    String name = 'Morning',
    UserDataStore? store,
    SettingsRepository? settings,
    List<Override> overrides = const [],
  }) async {
    rootBundle.clear();
    container = await pumpApp(
      tester,
      store: store,
      settings: settings,
      overrides: [
        ...overrides,
        poseSourceFactoryProvider.overrideWithValue(() {
          source = FakePoseSource();
          sources.add(source);
          return source;
        }),
        speakerFactoryProvider.overrideWithValue(() => speaker),
      ],
    );
    final gate = container.read(homeContentGateProvider).value;
    final content = (gate! as HomeContentReady).content;
    final exercises = <RunExercise>[];
    final steps = <RoutineStep>[];
    for (final id in ids) {
      final found = libraryExercise(content, id)!;
      exercises.add((catalogue: found.catalogue, exercise: found.exercise));
      steps.add(
        RoutineStep(
          exerciseId: id,
          dose: Dose.defaultFor(
            found.catalogue,
            content.catalogue.timing,
          ).copyWith(sets: sets),
        ),
      );
    }
    request = RoutineRunRequest(
      routine: Routine(name: name, steps: steps),
      exercises: exercises,
    );
    unawaited(routerOf(container).push<void>(Routes.run, extra: request));
    await tester.pumpAndSettle();
    return container;
  }

  /// The routine run opened by [openRoutine].
  late RoutineRunRequest request;

  /// Start now on a change-over, then waits for the step's data to load.
  Future<void> startStep() async {
    // Start now ignores taps just after the change-over opens.
    await tester.pump(ChangeOverView.tapGuard);
    final start = find.byKey(const ValueKey('change-over-start'));
    // Large text: Start now scrolls with the page, built only once in view.
    if (start.evaluate().isEmpty) {
      await tester.scrollUntilVisible(start, 200);
    }
    await tapKey(tester, 'change-over-start');
    await settleLoad();
  }

  /// Lets real async work (loading the exercise data) finish.
  Future<void> settleLoad() async {
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  /// Taps Start and waits for the exercise data to load.
  Future<void> start() async {
    final start = find.byKey(const ValueKey('start_exercise'));
    // Large text: Start scrolls with the page, built only once in view.
    if (start.evaluate().isEmpty) {
      await tester.scrollUntilVisible(start, 200);
    }
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await settleLoad();
  }

  /// "I'm set up", then the recorded take: set 1 of the wall slide.
  Future<void> setUpAndPlay() async {
    final setUp = find.text("I'm set up");
    await tester.ensureVisible(setUp);
    await tester.tap(setUp);
    await tester.pump();
    await play();
  }

  /// Plays the recorded take into the current camera source.
  Future<void> play() async {
    expect(source.running, isTrue);
    for (final f in wallSlideLiveTake) {
      source.emit(f.timestamp, f);
    }
    await tester.pumpAndSettle();
  }

  /// Taps the summary's main button. On a summary with its rest running
  /// (D58) that is Start now, which ignores taps just after it opens.
  Future<void> leaveSummary() async {
    if (find.byKey(const Key('summary-rest')).evaluate().isNotEmpty) {
      await tester.pump(RunCountdown.tapGuard);
    }
    await tapKey(tester, 'summary-done');
  }

  /// Start now on the summary's running rest (D58), then waits for set
  /// 2's camera.
  Future<void> startNow() async {
    await leaveSummary();
    await settleLoad();
  }
}

/// Sets the exercise screen's dose to [sets] in the dose sheet, from the
/// catalogue's 1, and closes the sheet with Done.
Future<void> setSets(WidgetTester tester, int sets) async {
  // On a small phone the dose card may start below the fold.
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('dose_change')),
    100,
    scrollable: find
        .descendant(
          of: find.byType(ExerciseScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tapKey(tester, 'dose_change');
  for (var i = 1; i < sets; i++) {
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('dose_sets')),
        matching: find.byKey(const ValueKey('stepper-increase')),
      ),
    );
    await tester.pump();
  }
  await tapText(tester, 'Done');
}
