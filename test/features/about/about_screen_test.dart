import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/about/about_screen.dart';

void main() {
  testWidgets('shows the About and credits title', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text('About and credits'), findsOneWidget);
  });

  testWidgets('credits the bundled fonts and their licence', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text(fontLicenceStatement), findsOneWidget);
    expect(fontLicenceStatement, contains('Inter'));
    expect(fontLicenceStatement, contains('Space Grotesk'));
    expect(fontLicenceStatement, contains('SIL Open Font License 1.1'));
  });
}
