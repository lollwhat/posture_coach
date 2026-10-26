import 'package:flutter_test/flutter_test.dart';

import 'package:posture_coach/main.dart';

void main() {
  testWidgets('dev home offers the pose spike', (tester) async {
    await tester.pumpWidget(const PostureCoachApp());
    expect(find.text('Pose spike'), findsOneWidget);
  });
}
