import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/build_flags.dart';
import 'package:posture_coach/app/routes.dart';
import 'package:posture_coach/features/home/home_screen.dart';

import 'support/test_content.dart';

void main() {
  testWidgets('dev home offers the pose spike in a debug build', (
    tester,
  ) async {
    final container = await pumpApp(tester, devTools: true);
    await tester.tap(find.byTooltip('Developer tools'));
    await tester.pumpAndSettle();
    expect(find.text('Pose spike'), findsOneWidget);
    expect(locationOf(container), Routes.dev);
  });

  testWidgets('the real provider enables developer tools in a debug build', (
    tester,
  ) async {
    // Tests run in debug mode, with no override of the provider.
    final container = await pumpApp(tester, devTools: null);
    expect(find.byTooltip('Developer tools'), findsOneWidget);
    expect(allRoutePaths(container), contains(Routes.dev));
  });

  testWidgets('a normal build offers no recording mode (D10, NF-4)', (
    tester,
  ) async {
    expect(kRecordingMode, isFalse);
    final container = await pumpApp(tester, devTools: true);
    routerOf(container).push(Routes.dev);
    await tester.pumpAndSettle();
    expect(find.text('Record fixture'), findsNothing);
  });

  testWidgets('a build without developer tools has no dev route or button', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    expect(find.byTooltip('Developer tools'), findsNothing);
    expect(allRoutePaths(container), isNot(contains(Routes.dev)));
  });

  testWidgets('in a build without developer tools, /dev opens home', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    routerOf(container).go(Routes.dev);
    await tester.pumpAndSettle();
    expect(locationOf(container), Routes.home);
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
