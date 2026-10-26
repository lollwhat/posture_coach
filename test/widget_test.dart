import 'package:flutter_test/flutter_test.dart';

import 'package:posture_coach/app/build_flags.dart';
import 'package:posture_coach/main.dart';

void main() {
  testWidgets('dev home offers the pose spike', (tester) async {
    await tester.pumpWidget(const PostureCoachApp());
    expect(find.text('Pose spike'), findsOneWidget);
  });

  testWidgets('a normal build offers no recording mode (D10, NF-4)', (
    tester,
  ) async {
    expect(kRecordingMode, isFalse);
    await tester.pumpWidget(const PostureCoachApp());
    expect(find.text('Record fixture'), findsNothing);
  });
}
