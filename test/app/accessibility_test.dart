/// Accessibility of the disclaimer, Home, the routine builder, the exercise
/// screen, the content stop screens, History and About (NF-8; there is no separate
/// accessibility requirement): screen-reader labels and order, large text,
/// contrast and tap targets.
///
/// These checks cannot replace a VoiceOver pass on the iPhone.
library;

import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/accessible_layout.dart';
import 'package:posture_coach/app/content_assets.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/home/home_content.dart';
import 'package:posture_coach/features/home/home_screen.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';

import 'package:posture_coach/features/history/history_providers.dart';

import '../support/accessibility.dart';
import '../support/routine_data.dart';
import '../support/test_content.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

AssetReader _brokenContent() => testAssetReader({homePath: '{"bodyParts": 3'});

Future<void> _openExercise(
  WidgetTester tester,
  String id, {
  UserDataStore? store,
}) async {
  await pumpApp(tester, store: store);
  await scrollAndTap(tester, _key('tab-Exercises'));
  await scrollAndTap(tester, _key('exercise_$id'));
}

/// Thursday 10 Dec 2026, as in the Home mockup.
final _clock = clockProvider.overrideWithValue(() => DateTime(2026, 12, 10, 9));

/// A store with two routines (one with a view change) and a run this week.
Future<InMemoryUserDataStore> _withRoutines() async {
  final store = InMemoryUserDataStore();
  final morning = await storeRoutine(
    store,
    'Physio plan, morning',
    ['wall_slide', 'split_squat', 'wall_slide'],
    at: DateTime(2026, 12, 1),
    sets: 2,
  );
  await storeRoutine(store, 'Evening legs', [
    'split_squat',
  ], at: DateTime(2026, 12, 2));
  await storeRoutineRun(store, morning, at: DateTime(2026, 12, 8, 7));
  return store;
}

Future<void> _openBuilder(WidgetTester tester, String location) async {
  final store = await _withRoutines();
  final container = await pumpApp(tester, store: store, overrides: [_clock]);
  routerOf(container).go(location);
  await tester.pumpAndSettle();
}

/// A screen in scope: how to get there, and the controls a user needs on it.
typedef _Screen = ({
  Future<void> Function(WidgetTester tester) open,
  List<Finder> controls,
});

final _screens = <String, _Screen>{
  'disclaimer': (
    open: (tester) async {
      await pumpApp(tester, onboarding: const OnboardingRecord());
    },
    controls: [_key('accept_disclaimer')],
  ),
  'home': (
    open: (tester) async {
      await pumpApp(tester, overrides: [_clock]);
    },
    // In page order: the check scrolls down to each in turn.
    controls: [
      find.byTooltip('About'),
      _key('routine_card_start'),
      _key('preset_upper_body'),
      _key('preset_edit_upper_body'),
      _key('new_routine'),
    ],
  ),
  'home: two routines, a run this week, developer tools': (
    open: (tester) async {
      final store = await _withRoutines();
      await pumpApp(tester, store: store, devTools: true, overrides: [_clock]);
    },
    controls: [
      _key('routine_card_start'),
      _key('new_routine'),
      // Most recently saved first.
      _key('routine_2'),
      _key('routine_1'),
    ],
  ),
  'home: placeholder banner': (
    open: (tester) async {
      await pumpApp(
        tester,
        assets: placeholderHomeContent(),
        allowPlaceholder: true,
        overrides: [_clock],
      );
    },
    controls: [_key('routine_card_start')],
  ),
  'builder: new routine': (
    open: (tester) => _openBuilder(tester, Routes.newRoutine),
    controls: [
      _key('builder_cancel'),
      _key('routine_name'),
      _key('add_exercise'),
      _key('builder_primary'),
    ],
  ),
  'builder: saved routine with a view change': (
    open: (tester) => _openBuilder(tester, Routes.routine(1)),
    controls: [
      _key('builder_cancel'),
      _key('builder_delete'),
      _key('step_0'),
      _key('step_1'),
      _key('step_2'),
      _key('add_exercise'),
      _key('builder_primary'),
    ],
  ),
  'builder: preset': (
    open: (tester) => _openBuilder(tester, Routes.preset('full_routine')),
    controls: [_key('step_0'), _key('step_1'), _key('builder_primary')],
  ),
  'ready: saved routine (R7)': (
    open: (tester) async {
      await _openBuilder(tester, Routes.routine(1));
      await scrollAndTap(tester, _key('builder_primary'));
      await tester.pumpAndSettle();
    },
    controls: [
      _key('builder_cancel'),
      _key('ready_save_order'),
      _key('ready_start'),
    ],
  ),
  'ready: preset (R7)': (
    open: (tester) async {
      await _openBuilder(tester, Routes.preset('full_routine'));
      await scrollAndTap(tester, _key('builder_primary'));
      await tester.pumpAndSettle();
    },
    controls: [_key('builder_cancel'), _key('ready_start')],
  ),
  'exercise: wall slide': (
    open: (tester) => _openExercise(tester, 'wall_slide'),
    // In page order: the check scrolls down to each in turn.
    controls: [
      find.byType(BackButton),
      _key('dose_change'),
      _key('open_setup'),
      _key('start_exercise'),
    ],
  ),
  'exercise: split squat': (
    open: (tester) => _openExercise(tester, 'split_squat'),
    controls: [_key('start_exercise')],
  ),
  'exercises tab': (
    open: (tester) async {
      final store = InMemoryUserDataStore();
      await storeRun(store, 'wall_slide', at: DateTime(2026, 12, 1, 9));
      final container = await pumpApp(tester, store: store);
      routerOf(container).go(Routes.exercises);
      await tester.pumpAndSettle();
    },
    controls: [
      _key('filter_all'),
      _key('filter_shoulders_upper_back'),
      _key('filter_hips_legs'),
      _key('exercise_wall_slide'),
      _key('exercise_split_squat'),
    ],
  ),
  'content not ready': (
    open: (tester) async {
      await pumpApp(tester, assets: placeholderHomeContent());
    },
    controls: [],
  ),
  'content load failed': (
    open: (tester) async {
      await pumpApp(tester, assets: _brokenContent());
    },
    controls: [],
  ),
  'history (empty)': (
    open: (tester) async {
      final container = await pumpApp(tester);
      unawaited(routerOf(container).push<void>(Routes.history));
      await tester.pumpAndSettle();
    },
    // Delete all my data is on About since D62.
    controls: [_key('history_browse_exercises')],
  ),
  'history (two exercises, chart and rep rows, M10)': (
    open: (tester) async {
      final store = InMemoryUserDataStore();
      final history = store.exerciseHistory;
      for (final id in ['wall_slide', 'split_squat']) {
        final entry = await history.startEntry(
          testSet(
            id,
            name: id == 'wall_slide' ? 'Wall slide' : 'Split squat',
            at: DateTime(2026, 11, 20, 9),
            flags: [
              [],
              ['uneven_elbow_height'],
            ],
            coachedSide: id == 'split_squat' ? Side.left : null,
          ),
        );
        await history.finishEntry(entry, DateTime(2026, 11, 20, 9, 5));
        await history.rateEntry(entry, FeelRating.aboutRight);
      }
      final container = await pumpApp(tester, store: store);
      unawaited(routerOf(container).push<void>(Routes.history));
      await tester.pumpAndSettle();
      // M10's list is History's Exercises view since R5.
      await scrollAndTap(tester, _key('segment-Exercises'));
    },
    controls: [
      _key('history_chart_wall_slide'),
      _key('history_chart_split_squat'),
    ],
  ),
  'about': (
    open: (tester) async {
      final container = await pumpApp(tester);
      unawaited(routerOf(container).push<void>(Routes.about));
      await tester.pumpAndSettle();
    },
    controls: [find.byType(BackButton), _key('delete_all')],
  ),
  'first-run intro (D62)': (
    open: (tester) async {
      await pumpApp(
        tester,
        onboarding: const OnboardingRecord(
          disclaimerAccepted: true,
          introDue: true,
        ),
      );
    },
    controls: [_key('intro_skip'), _key('intro_next')],
  ),
};

/// Sheets over the exercise screen. Their contrast and tap targets are
/// checked on the sheet alone (`dose_sheet_test.dart`), since the contrast
/// check would also measure the page seen through the scrim; here, large
/// text and headings.
final _sheets = <String, _Screen>{
  'exercise: dose sheet': (
    open: (tester) async {
      await _openExercise(tester, 'wall_slide');
      await scrollAndTap(tester, _key('dose_change'));
    },
    controls: [
      find.byTooltip('Fewer sets'),
      find.byTooltip('More sets'),
      find.byTooltip('Fewer reps'),
      find.byTooltip('More reps'),
      find.byTooltip('Shorter rest'),
      find.byTooltip('Longer rest'),
      find.text('Reset'),
      find.text('Done'),
    ],
  ),
  'exercise: setup and how it\'s coached': (
    open: (tester) async {
      await _openExercise(tester, 'wall_slide');
      await scrollAndTap(tester, _key('open_setup'));
    },
    controls: [find.text('Done')],
  ),
};

void main() {
  final platforms = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  group('tap targets, labels and contrast (NF-8)', () {
    for (final MapEntry(key: name, value: screen) in _screens.entries) {
      testWidgets(name, (tester) async {
        useScreen(tester, tallScreen);
        await screen.open(tester);
        for (final control in screen.controls) {
          expect(control, findsOneWidget);
        }
        await expectMeetsGuidelines(tester);
      }, variant: platforms);
    }
  });

  group('large text on a small phone (NF-8)', () {
    for (final scale in [1.0, 2.0, 3.0]) {
      for (final MapEntry(key: name, value: screen) in {
        ..._screens,
        ..._sheets,
      }.entries) {
        testWidgets(
          '$name at text scale $scale',
          (tester) async {
            useScreen(tester, smallPhone, textScale: scale);
            await screen.open(tester);
            await expectPageReadable(tester);
            for (final control in screen.controls) {
              await expectReachable(tester, control);
            }
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );
      }
    }

    testWidgets('at standard text sizes Start and "I understand" stay on '
        'screen without scrolling', (tester) async {
      useScreen(tester, smallPhone, textScale: 1.35);
      await pumpApp(tester, onboarding: const OnboardingRecord());
      expect(find.text(disclaimerAccept).hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await _openExercise(tester, 'wall_slide');
      expect(find.text('Start').hitTestable(), findsOneWidget);
    });
  });

  group('screen reader (NF-8)', () {
    SemanticsData semanticsOf(WidgetTester tester, Finder finder) =>
        tester.getSemantics(finder).getSemanticsData();

    final headings = <String, List<String>>{
      'disclaimer': [disclaimerTitle],
      'home': ['Thursday', 'Presets', 'My routines'],
      'builder: new routine': ['New routine'],
      'builder: saved routine with a view change': ['Edit routine'],
      'exercise: wall slide': ['Wall slide'],
      'exercise: setup and how it\'s coached': [
        "Setup and how it's coached",
        'How to set up',
        'What it works',
        'What the cues watch for',
      ],
      'exercise: dose sheet': ['Wall slide dose'],
      'exercises tab': ['Exercises'],
      'content not ready': ['Content not ready'],
      'content load failed': ["The app can't continue"],
      'about': ['About and credits', 'Credits'],
      'first-run intro (D62)': ['Set up your phone'],
      'history (two exercises, chart and rep rows, M10)': [
        'Wall slide',
        'Split squat',
      ],
    };
    for (final MapEntry(key: name, value: titles) in headings.entries) {
      testWidgets('$name: titles are headings', (tester) async {
        final handle = tester.ensureSemantics();
        useScreen(tester, tallScreen);
        await (_screens[name] ?? _sheets[name])!.open(tester);
        for (final title in titles) {
          // The exercise name is also the app-bar title; the heading is the
          // one in the page. A tab's label ("Exercises") is not the page's.
          final inTabBar = find.descendant(
            of: find.byKey(const ValueKey('tab_bar')),
            matching: find.text(title),
          );
          final finder = find
              .byElementPredicate(
                (e) =>
                    e.widget is Text &&
                    (e.widget as Text).data == title &&
                    !inTabBar.evaluate().contains(e),
              )
              .last;
          expect(
            semanticsOf(tester, finder).flagsCollection.isHeader,
            isTrue,
            reason: title,
          );
        }
        handle.dispose();
      });
    }

    testWidgets('a heading is its own item, apart from the text beside it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      // Inside one list item, where neighbouring texts are otherwise merged.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: const [
                Column(children: [ScreenHeading('A title'), Text('Some text')]),
              ],
            ),
          ),
        ),
      );

      final heading = semanticsOf(tester, find.text('A title'));
      expect(heading.label, 'A title');
      expect(heading.flagsCollection.isHeader, isTrue);
      expect(
        semanticsOf(tester, find.text('Some text')).flagsCollection.isHeader,
        isFalse,
      );
      handle.dispose();
    });

    testWidgets('the disclaimer is read top to bottom, bullets skipped', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _screens['disclaimer']!.open(tester);
      expect(readingOrder(tester), [
        disclaimerTitle,
        disclaimerIntro,
        ...disclaimerPoints,
        disclaimerAccept,
      ]);
      handle.dispose();
    });

    testWidgets('home is read top to bottom: the day, the week, the routine '
        'card and Start, the presets, then My routines with New and each '
        'routine', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      final store = await _withRoutines();
      await pumpApp(tester, store: store, overrides: [_clock]);
      final order = readingOrder(tester);
      int at(Pattern p) => order.indexWhere((l) => l.contains(p));
      expect(order, contains('Tuesday, session done'));
      expect(order, contains('Thursday, today'));
      expect(at('Thursday'), lessThan(at('1 session this week')));
      expect(at('1 session this week'), lessThan(at('Monday')));
      expect(at('Sunday'), lessThan(at('Last done Tue 8 Dec')));
      expect(at('Last done Tue 8 Dec'), lessThan(order.indexOf('Start')));
      expect(order.indexOf('Start'), lessThan(at('Presets')));
      expect(at('Presets'), lessThan(at('Upper body')));
      expect(at('Full routine'), lessThan(at('My routines')));
      expect(at('My routines'), lessThan(at('New routine')));
      expect(at('New routine'), lessThan(at('Evening legs')));
      // The routine card names it too; the row is the last.
      expect(
        at('Evening legs'),
        lessThan(order.lastIndexWhere((l) => l.startsWith('Physio plan'))),
      );
      expect(
        order,
        contains('Physio plan, morning\nWall slide, split squat and 1 more'),
      );
      handle.dispose();
    });

    testWidgets('a builder step is one button read as its name and dose in '
        'words', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _openBuilder(tester, Routes.routine(1));
      expect(
        readingOrder(tester),
        contains(
          'Split squat, 2 sets of 10 reps on each side, 30 seconds rest '
          'between sets',
        ),
      );
      handle.dispose();
    });

    testWidgets('the exercise screen is read top to bottom: name, view, '
        'works and watches for, the dose, setup, the stop note, then Start', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _screens['exercise: wall slide']!.open(tester);
      final order = readingOrder(tester);
      int at(Pattern p) => order.indexWhere((l) => l.contains(p));
      expect(at('Back'), lessThan(at('Wall slide')));
      expect(at('Wall slide'), lessThan(at('Front view')));
      expect(at('Front view'), lessThan(at('Phone')));
      expect(at('Phone'), lessThan(at('Works')));
      expect(at('Works'), lessThan(at('Watches for')));
      // The dose in words, then its button.
      expect(
        order,
        contains('Dose, 1 set of 10 reps, 30 seconds rest between sets'),
      );
      expect(at('Watches for'), lessThan(at('Dose, ')));
      expect(at('Dose, '), lessThan(at('Change dose')));
      expect(at('Change dose'), lessThan(at("Setup and how it's coached")));
      expect(
        at("Setup and how it's coached"),
        lessThan(at('If it causes pain')),
      );
      expect(at('If it causes pain'), lessThan(order.lastIndexOf('Start')));
      handle.dispose();
    });

    testWidgets('the setup sheet is read top to bottom: setup steps with '
        'their numbers, then the learn note; bullets skipped', (tester) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      await _sheets['exercise: setup and how it\'s coached']!.open(tester);
      final order = readingOrder(tester);
      int at(Pattern p) => order.indexWhere((l) => l.contains(p));
      expect(order.where((l) => l.startsWith('1.')), hasLength(1));
      expect(at('How to set up'), lessThan(at('1.')));
      expect(at('1.'), lessThan(at('What it works')));
      expect(at('What it works'), lessThan(at('What the cues watch for')));
      expect(order.where((l) => l.trim() == '•'), isEmpty);
      handle.dispose();
    });

    testWidgets('kept screens are read one item at a time, in order', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreen(tester, tallScreen);
      final expected = <String, List<Object>>{
        'content not ready': [
          'Content not ready',
          startsWith('The exercises in this version'),
        ],
        'content load failed': [
          "The app can't continue",
          startsWith("The app's exercises could not be loaded"),
          // Developer detail, shown in debug builds only.
          startsWith('FormatException'),
        ],
        'about': [
          'Back',
          'About and credits',
          'Version 1.0.0',
          // Rows that open the safety advice and privacy pages (polish).
          'Safety advice',
          'Privacy',
          // Moved here from History (D62).
          'Delete all my data',
          'Credits',
          // V1: the bundled fonts' licence credit (visual design spec 3).
          startsWith('Font: Manrope'),
          startsWith('Pose detection: Google ML Kit'),
          'Open-source licences',
          // About is in the Home tab: the tab bar follows the page (D51).
          'Home',
          'Exercises',
          'History',
        ],
      };
      for (final MapEntry(key: name, value: order) in expected.entries) {
        // A fresh app for each page.
        await tester.pumpWidget(const SizedBox());
        await _screens[name]!.open(tester);
        expect(readingOrder(tester), order, reason: name);
      }
      handle.dispose();
    });

    testWidgets('the loading screen has a label', (tester) async {
      final handle = tester.ensureSemantics();
      final never = Completer<String>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            assetReaderProvider.overrideWithValue((_) => never.future),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump();

      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      handle.dispose();
    });
  });

  group('theme contrast, WCAG AA (NF-8)', () {
    double ratio(Color a, Color b) {
      final (la, lb) = (a.computeLuminance(), b.computeLuminance());
      final (light, dark) = la > lb ? (la, lb) : (lb, la);
      return (light + 0.05) / (dark + 0.05);
    }

    testWidgets('text pairs reach 4.5:1 and control outlines 3:1', (
      tester,
    ) async {
      await pumpApp(tester);
      final scheme = Theme.of(
        tester.element(find.byType(HomeScreen)),
      ).colorScheme;

      final text = {
        'body text': (scheme.onSurface, scheme.surface),
        'secondary text': (scheme.onSurfaceVariant, scheme.surface),
        'filled button': (scheme.onPrimary, scheme.primary),
        'outlined button and selected answer': (scheme.primary, scheme.surface),
        'urgent title': (scheme.error, scheme.surface),
        'placeholder banner': (scheme.onErrorContainer, scheme.errorContainer),
      };
      for (final MapEntry(key: what, value: (fg, bg)) in text.entries) {
        expect(ratio(fg, bg), greaterThanOrEqualTo(4.5), reason: what);
      }
      final controls = {
        'outlined button border': (scheme.outline, scheme.surface),
        'unchecked box and radio': (scheme.onSurfaceVariant, scheme.surface),
        'checked box': (scheme.primary, scheme.surface),
        'warning icon': (scheme.error, scheme.surface),
      };
      for (final MapEntry(key: what, value: (fg, bg)) in controls.entries) {
        expect(ratio(fg, bg), greaterThanOrEqualTo(3), reason: what);
      }
    });
  });
}
