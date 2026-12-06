import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/accessibility.dart';

/// [expectReachable] and [scrollAndTap] themselves (NF-8): a widget taller
/// than the screen, such as a home card at three times the text size on a
/// small phone, is reachable by its visible part; anything covered is not.
void main() {
  Future<bool> fails(Future<void> Function() check) async {
    try {
      await check();
    } on TestFailure {
      return true;
    }
    return false;
  }

  Widget page(Widget tall, {bool covered = false}) => MaterialApp(
    home: Scaffold(
      body: Stack(
        children: [
          ListView(children: [tall, const SizedBox(height: 900)]),
          if (covered)
            const Positioned.fill(
              child: AbsorbPointer(child: SizedBox.expand()),
            ),
        ],
      ),
    ),
  );

  testWidgets('a widget taller than the screen is tapped where it shows', (
    tester,
  ) async {
    useScreen(tester, smallPhone);
    var taps = 0;
    await tester.pumpWidget(
      page(
        GestureDetector(
          key: const Key('tall'),
          onTap: () => taps++,
          child: Container(height: 1200, color: Colors.blue),
        ),
      ),
    );
    await scrollAndTap(tester, find.byKey(const Key('tall')));
    expect(taps, 1);
  });

  testWidgets('a tall widget whose visible part is covered is not reachable', (
    tester,
  ) async {
    useScreen(tester, smallPhone);
    await tester.pumpWidget(
      page(Container(key: const Key('tall'), height: 1200), covered: true),
    );
    expect(
      await fails(() => expectReachable(tester, find.byKey(const Key('tall')))),
      isTrue,
    );
  });

  testWidgets('a short widget covered at its centre is not reachable', (
    tester,
  ) async {
    useScreen(tester, smallPhone);
    await tester.pumpWidget(
      page(Container(key: const Key('short'), height: 100), covered: true),
    );
    expect(
      await fails(
        () => expectReachable(tester, find.byKey(const Key('short'))),
      ),
      isTrue,
    );
  });
}
