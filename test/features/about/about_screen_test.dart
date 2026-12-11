import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/about/about_screen.dart';
import 'package:posture_coach/features/coaching/camera_privacy_note.dart';
import 'package:posture_coach/features/onboarding/disclaimer_copy.dart';

void main() {
  testWidgets('shows the About and credits title', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text('About and credits'), findsOneWidget);
  });

  testWidgets('credits the bundled font and its licence (D56)', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text(fontLicenceStatement), findsOneWidget);
    expect(fontLicenceStatement, contains('Manrope'));
    expect(fontLicenceStatement, isNot(contains('Inter')));
    expect(fontLicenceStatement, isNot(contains('Newsreader')));
    expect(fontLicenceStatement, contains('SIL Open Font License 1.1'));
  });

  testWidgets('Safety advice repeats the disclaimer word for word (D43)', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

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
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    await tester.tap(find.byKey(const ValueKey('about_privacy')));
    await tester.pumpAndSettle();
    expect(find.text(cameraPrivacyStatement), findsOneWidget);
    expect(find.text(aboutStorageStatement), findsOneWidget);
  });

  testWidgets('credits the pose detector and opens the licences page', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text('Version $appVersion'), findsOneWidget);
    final licences = find.byKey(const ValueKey('about_licences'));
    await tester.scrollUntilVisible(licences, 100);
    expect(find.text(poseDetectionCredit), findsOneWidget);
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
