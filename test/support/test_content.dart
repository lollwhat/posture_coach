import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posture_coach/app/app.dart';
import 'package:posture_coach/app/dev_tools.dart';
import 'package:posture_coach/app/router.dart';
import 'package:posture_coach/features/exercise/demonstration.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/app/content_assets.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

/// Reads assets from the project folder, with [overrides] by asset path. A
/// null override makes that asset missing.
AssetReader testAssetReader([Map<String, String?> overrides = const {}]) =>
    (path) async {
      if (overrides.containsKey(path)) {
        return overrides[path] ?? (throw StateError('Missing asset $path'));
      }
      return File(path).readAsStringSync();
    };

/// The shipped content files, with [change] applied to the decoded JSON
/// of the file at [path].
AssetReader changedContent(
  String path,
  void Function(Map<String, Object?> json) change,
) {
  final json =
      jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
  change(json);
  return testAssetReader({path: jsonEncode(json)});
}

/// The shipped content with the home catalogue marked as a placeholder
/// (D19).
AssetReader placeholderHomeContent() =>
    changedContent(homePath, (json) => json['status'] = 'placeholder');

const completedOnboarding = OnboardingRecord(
  disclaimerAccepted: true,
  privacyAcknowledged: true,
);

/// Pumps the whole app and returns its provider container. By default the
/// shipped content files (provisional, so a release build runs them, D19)
/// and a completed onboarding.
///
/// [demonstrations] is off by default: the exercise screen then has no
/// demonstration player (M12), whose endless loop would keep
/// `pumpAndSettle` from ever settling (developer's choice, 6 Dec). Tests
/// that turn it on pump by time on the exercise screen. A test that
/// overrides `demonstrationProvider` in [overrides] must also pass
/// `demonstrations: true`, or the two overrides clash.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  OnboardingRecord onboarding = completedOnboarding,
  AssetReader? assets,
  bool allowPlaceholder = false,
  bool? devTools = false,
  SettingsRepository? settings,
  UserDataStore? store,
  StoredAtStart stored = const StoredAtStart(),
  List<Override> overrides = const [],
  bool demonstrations = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...overrides,
        if (!demonstrations)
          demonstrationProvider.overrideWith((ref, id) async => null),
        settingsRepositoryProvider.overrideWithValue(
          settings ?? InMemorySettingsRepository(onboarding),
        ),
        initialOnboardingProvider.overrideWithValue(onboarding),
        userDataStoreProvider.overrideWithValue(
          store ?? InMemoryUserDataStore(),
        ),
        initialStoredDataProvider.overrideWithValue(stored),
        assetReaderProvider.overrideWithValue(assets ?? testAssetReader()),
        allowPlaceholderContentProvider.overrideWithValue(allowPlaceholder),
        // Null leaves the real, build-mode based provider in place.
        if (devTools != null)
          devToolsEnabledProvider.overrideWithValue(devTools),
      ],
      child: const PostureCoachApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(PostureCoachApp)),
  );
}

GoRouter routerOf(ProviderContainer container) =>
    container.read(routerProvider);

String locationOf(ProviderContainer container) => routerOf(
  container,
).routerDelegate.currentConfiguration.last.matchedLocation;

/// Every route path registered in the app's router, the tab shell's
/// branches included.
List<String> allRoutePaths(ProviderContainer container) {
  Iterable<String> paths(List<RouteBase> routes) sync* {
    for (final route in routes) {
      if (route is GoRoute) yield route.path;
      yield* paths(route.routes);
    }
  }

  return [...paths(routerOf(container).configuration.routes)];
}

/// Taps a widget by key after scrolling it into view.
Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens [exerciseId]'s exercise screen as a user does since R4 rebuilt
/// Home: the Exercises tab, then the exercise's row.
Future<void> openExerciseFromLibrary(
  WidgetTester tester, {
  required String exerciseId,
}) async {
  await tapKey(tester, 'tab-Exercises');
  // The list builds rows lazily: at large text the row may not exist yet.
  final row = find.byKey(ValueKey('exercise_$exerciseId'));
  await tester.scrollUntilVisible(
    row,
    200,
    scrollable: find.descendant(
      of: find.byKey(const ValueKey('exercises_list')),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

/// A coached set of [exerciseId] with one rep per entry of [flags] (the
/// rule ids each rep fired), starting at [at].
CompletedSet testSet(
  String exerciseId, {
  required DateTime at,
  String? name,
  List<List<String>> flags = const [[], []],
  Side? coachedSide,
  SelfReportedSide? selfReported,
}) => CompletedSet(
  exerciseId: exerciseId,
  exerciseName: name ?? exerciseId,
  startedAt: at,
  finishedAt: at.add(const Duration(minutes: 1)),
  isHold: false,
  held: Duration.zero,
  coachedSide: coachedSide,
  selfReported: selfReported,
  reps: [
    for (final (i, f) in flags.indexed)
      RepResult(
        number: i + 1,
        completedAt: Duration(seconds: 2 * (i + 1)),
        flaggedRules: f,
      ),
  ],
);

/// Stores a run of [exerciseId] in [store]: one set at [at], finished,
/// and rated [rating] if given. Returns the entry id.
Future<int> storeRun(
  UserDataStore store,
  String exerciseId, {
  required DateTime at,
  FeelRating? rating,
  bool finished = true,
}) async {
  final history = store.exerciseHistory;
  final id = await history.startEntry(testSet(exerciseId, at: at));
  if (finished) {
    await history.finishEntry(id, at.add(const Duration(minutes: 2)));
  }
  if (rating != null) await history.rateEntry(id, rating);
  return id;
}
