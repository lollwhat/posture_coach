import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/about/about_screen.dart';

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
}
