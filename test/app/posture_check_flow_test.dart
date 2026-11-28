/// The posture check in the app (HE-5, HE-1, HE-3): reachable from the
/// programme before any session, not behind Developer tools; its checks
/// appear in History and go with "Delete all my data".
library;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/history/history_screen.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/onboarding/onboarding_screens.dart';
import 'package:posture_coach/features/posture_check/posture_check_screen.dart';
import 'package:posture_coach/features/programme/programme_screen.dart';

import '../support/test_content.dart';

SavedPostureCheck _check(double head, DateTime at) => SavedPostureCheck(
  checkedAt: at,
  nearSide: Side.left,
  captures: 3,
  values: {
    PostureMeasure.headAngle: head,
    PostureMeasure.shoulderAheadOfHip: 0.08,
  },
);

Future<void> _answerIntake(WidgetTester tester) async {
  await tapKey(tester, 'region_shoulders');
  await tapText(tester, 'Continue');
  await answerRedFlagsNo(tester);
  await tapKey(tester, 'time_long');
  await tapKey(tester, 'shoulders_more_no');
  await tapText(tester, 'View my programme');
  expect(find.byType(ProgrammeScreen), findsOneWidget);
}

void main() {
  testWidgets('"Posture check" opens from the programme before the first '
      'session, with Developer tools off', (tester) async {
    final container = await pumpApp(tester, devTools: false);
    await _answerIntake(tester);
    await tapKey(tester, 'open_posture_check');
    expect(find.byType(PostureCheckScreen), findsOneWidget);
    expect(locationOf(container), Routes.postureCheck);
  });

  testWidgets('without a programme the posture check is not reachable', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    routerOf(container).go(Routes.postureCheck);
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.intake);
    expect(find.byType(PostureCheckScreen), findsNothing);
  });

  testWidgets('History shows posture checks newest first, and delete all '
      'removes them (HE-1, HE-3)', (tester) async {
    final store = InMemoryUserDataStore();
    await store.savePostureCheck(_check(51, DateTime(2026, 11, 20, 9)));
    await store.savePostureCheck(_check(53, DateTime(2026, 11, 27, 9)));
    await pumpApp(tester, store: store);
    await _answerIntake(tester);
    await tapKey(tester, 'open_history');
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('Posture checks'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('posture_check_0')),
        matching: find.textContaining('Head angle 53°'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('posture_check_1')),
        matching: find.textContaining('Head angle 51°'),
      ),
      findsOneWidget,
    );

    await tapKey(tester, 'delete_all');
    expect(find.textContaining('your posture checks'), findsOneWidget);
    await tapKey(tester, 'confirm_delete_all');
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(await store.postureChecks(), isEmpty);
  });
}
