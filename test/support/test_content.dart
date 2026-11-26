import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:posture_coach/app/app.dart';
import 'package:posture_coach/app/dev_tools.dart';
import 'package:posture_coach/app/router.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/intake/programme_content.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';

const questionnairePath = 'assets/programme/intake_questions.json';
const rulesPath = 'assets/programme/programme_rules.json';

const _yesNo = [
  {'id': 'yes', 'label': 'Yes'},
  {'id': 'no', 'label': 'No'},
];

/// The levels of the test red-flag questions `rf1` to `rf3`, in order: one of
/// each, urgent first (D27).
const testRedFlagLevels = {
  'rf1': 'urgent',
  'rf2': 'checkFirst',
  'rf3': 'outOfScope',
};

/// The advice title the test content gives each level.
String testAdviceTitle(String level) => 'Test advice title $level';

/// A made-up questionnaire: three regions, three red-flag questions (one per
/// level, [testRedFlagLevels]), the session time and one emphasis question
/// per region.
Map<String, Object?> testQuestionnaireJson({String status = 'reviewed'}) => {
  'questionnaireVersion': 'test-1',
  'status': status,
  'regions': [
    {'id': 'shoulders', 'label': 'Test shoulders'},
    {'id': 'hips', 'label': 'Test hips'},
    {'id': 'third', 'label': 'Test third region'},
  ],
  'redFlagQuestions': [
    for (final (i, MapEntry(key: id, value: level))
        in testRedFlagLevels.entries.indexed)
      {
        'id': id,
        'level': level,
        'text': 'Test safety question ${i + 1}',
        'status': status,
        'source': 'test',
      },
  ],
  'redFlagAdvice': {
    for (final level in testRedFlagLevels.values)
      level: {
        'title': testAdviceTitle(level),
        'body': ['Test advice text for $level.'],
        'status': status,
        'source': 'test',
      },
  },
  'questions': [
    {
      'id': 'time',
      'status': status,
      'kind': 'sessionTime',
      'text': 'Test time question',
      'options': [
        {'id': 'short', 'label': 'Short session', 'minutes': 5},
        {'id': 'long', 'label': 'Long session', 'minutes': 60},
      ],
    },
    for (final region in ['shoulders', 'hips', 'third'])
      {
        'id': '${region}_more',
        'status': status,
        'kind': 'emphasis',
        'region': region,
        'text': 'Test $region emphasis question',
        'options': _yesNo,
      },
  ],
};

/// A made-up rule table for [testQuestionnaireJson]. `wall_slide` and
/// `split_squat` have coaching files in `assets/exercises/`; `no_coaching`
/// does not (D16).
Map<String, Object?> testRulesJson({String status = 'reviewed'}) {
  Map<String, Object?> exercise(
    String id,
    String name,
    String region,
    Map<String, Object?> dosage,
  ) => {
    'id': id,
    'name': name,
    'region': region,
    'block': 'strengthening',
    'dosage': {'minSets': 1, ...dosage},
    'status': status,
    'source': 'test',
  };
  return {
    'ruleTableVersion': 'test-rules-1',
    'status': status,
    'timing': {
      'secondsPerRep': 1,
      'restSecondsBetweenSets': 0,
      'setupSecondsPerExercise': 0,
      'status': status,
      'source': 'test',
    },
    'exercises': [
      exercise('wall_slide', 'Test wall slide', 'shoulders', {
        'sets': 2,
        'reps': 8,
      }),
      exercise('split_squat', 'Test split squat', 'hips', {
        'sets': 3,
        'holdSeconds': 20,
        'perSide': true,
      }),
      exercise('no_coaching', 'Test uncoachable move', 'third', {
        'sets': 1,
        'reps': 5,
      }),
    ],
    'basePrograms': {
      'shoulders': [
        {'exercise': 'wall_slide', 'reason': 'Because you said shoulders.'},
      ],
      'hips': [
        {'exercise': 'split_squat', 'reason': 'Because you said hips.'},
      ],
      'third': [
        {'exercise': 'no_coaching', 'reason': 'Because you said third.'},
      ],
    },
    'rules': [
      for (final region in ['shoulders', 'hips', 'third'])
        {
          'id': '${region}_more_sets',
          'when': {
            'question': '${region}_more',
            'anyOf': ['yes'],
          },
          'then': [
            {
              'action': 'addSets',
              'region': region,
              'block': 'strengthening',
              'sets': 1,
            },
          ],
          'reason': 'Because you said yes to more $region work.',
          'status': status,
          'source': 'test',
        },
    ],
  };
}

/// Reads assets from the project folder, with [overrides] by asset path. A
/// null override makes that asset missing.
AssetReader testAssetReader([Map<String, String?> overrides = const {}]) =>
    (path) async {
      if (overrides.containsKey(path)) {
        return overrides[path] ?? (throw StateError('Missing asset $path'));
      }
      return File(path).readAsStringSync();
    };

/// Reviewed (non-placeholder) test content.
AssetReader reviewedContent() => testAssetReader({
  questionnairePath: jsonEncode(testQuestionnaireJson()),
  rulesPath: jsonEncode(testRulesJson()),
});

const completedOnboarding = OnboardingRecord(
  disclaimerAccepted: true,
  adultConfirmed: true,
  privacyAcknowledged: true,
);

/// Pumps the whole app and returns its provider container.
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
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...overrides,
        settingsRepositoryProvider.overrideWithValue(
          settings ?? InMemorySettingsRepository(onboarding),
        ),
        initialOnboardingProvider.overrideWithValue(onboarding),
        userDataStoreProvider.overrideWithValue(
          store ?? InMemoryUserDataStore(),
        ),
        initialStoredDataProvider.overrideWithValue(stored),
        assetReaderProvider.overrideWithValue(assets ?? reviewedContent()),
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

/// Every route path registered in the app's router.
List<String> allRoutePaths(ProviderContainer container) => [
  for (final route in routerOf(container).configuration.routes)
    if (route is GoRoute) route.path,
];

/// Taps a widget by key after scrolling it into view.
Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Answers "no" to every red-flag question, one at a time (D27).
Future<void> answerRedFlagsNo(WidgetTester tester) async {
  for (final id in testRedFlagLevels.keys) {
    await tapKey(tester, '${id}_no');
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
