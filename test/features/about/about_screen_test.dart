import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/about/about_screen.dart';
import 'package:posture_coach/features/coaching/camera_privacy_note.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';

void main() {
  testWidgets('shows the About and credits title', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AboutScreen())),
    );

    expect(find.text('About and credits'), findsOneWidget);
  });

  testWidgets('Delete all my data sits under Privacy, before the credits, '
      'and asks first (HE-3, D62)', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AboutScreen())),
    );
    final privacy = tester.getRect(find.byKey(const ValueKey('about_privacy')));
    final delete = tester.getRect(find.byKey(const ValueKey('delete_all')));
    final credits = tester.getRect(find.text('Credits'));
    expect(delete.top, greaterThanOrEqualTo(privacy.bottom));
    expect(delete.bottom, lessThanOrEqualTo(credits.top));
    await tester.tap(find.byKey(const ValueKey('delete_all')));
    await tester.pumpAndSettle();
    expect(find.text('Delete all your data?'), findsOneWidget);
    expect(aboutStorageStatement, contains('About'));
    expect(aboutStorageStatement, isNot(contains('History')));
  });

  testWidgets('credits the bundled font and its licence (D56)', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AboutScreen())),
    );

    expect(find.text(fontLicenceStatement), findsOneWidget);
    expect(fontLicenceStatement, contains('Manrope'));
    expect(fontLicenceStatement, isNot(contains('Inter')));
    expect(fontLicenceStatement, isNot(contains('Newsreader')));
    expect(fontLicenceStatement, contains('SIL Open Font License 1.1'));
  });

  testWidgets('Safety advice repeats the disclaimer word for word (D43)', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AboutScreen())),
    );

    await tester.tap(find.byKey(const ValueKey('about_safety')));
    await tester.pumpAndSettle();
    expect(find.byType(AboutSafetyScreen), findsOneWidget);
    for (final line in [disclaimerIntro, ...disclaimerPoints]) {
      await tester.scrollUntilVisible(find.text(line), 100);
      expect(find.text(line), findsOneWidget);
    }
  });

  testWidgets('Privacy says frames and records stay on the phone (NF-4)', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AboutScreen())),
    );

    await tester.tap(find.byKey(const ValueKey('about_privacy')));
    await tester.pumpAndSettle();
    expect(find.text(cameraPrivacyStatement), findsOneWidget);
    expect(find.text(aboutStorageStatement), findsOneWidget);
  });

  testWidgets('credits the pose detector and opens the licences page', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AboutScreen())),
    );

    expect(find.text('Version $appVersion'), findsOneWidget);
    final licences = find.byKey(const ValueKey('about_licences'));
    await tester.scrollUntilVisible(licences, 100);
    expect(find.text(poseDetectionCredit), findsOneWidget);
    // About is one row longer since D62: the row can stop at the edge of
    // the 800 x 600 test view, under the pinned area, so bring it in.
    await tester.ensureVisible(licences);
    await tester.pumpAndSettle();
    await tester.tap(licences);
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });

  test('the version shown matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([^+\s]+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(appVersion, version);
  });
}
