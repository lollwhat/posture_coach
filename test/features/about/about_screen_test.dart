import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/about/about_screen.dart';

void main() {
  testWidgets('shows the Open Government Licence v3.0 statement (NHS content)', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text('About and credits'), findsOneWidget);
    expect(
      find.text(
        'Contains public sector information licensed under the Open Government '
        'Licence v3.0',
      ),
      findsOneWidget,
    );
  });
}
