import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/widgets/history_chart.dart';

HistoryChartPoint _point(int id, int withoutCue, int total) =>
    HistoryChartPoint(
      entryId: id,
      startedAt: DateTime(2026, 12, id),
      withoutCue: withoutCue,
      total: total,
      finished: true,
    );

HistoryChartPainter _painter(List<HistoryChartPoint> points) =>
    HistoryChartPainter(
      points: points,
      withoutCue: Colors.black,
      withCue: Colors.black,
      baseline: Colors.black,
    );

void main() {
  group('HistoryChartPainter (M10)', () {
    const size = Size(200, 100);

    test('bars share one scale, the most reps of any bar: the solid part '
        'is reps without a cue, the dashed part sits on top of it', () {
      final bars = _painter([_point(1, 6, 8), _point(2, 4, 4)]).barsFor(size);
      // 8 reps is the full height: 12.5 per rep.
      expect(bars[0].withoutCue!.top, 100 - 6 * 12.5);
      expect(bars[0].withoutCue!.bottom, 100);
      expect(bars[0].withCue!.bottom, bars[0].withoutCue!.top);
      expect(bars[0].withCue!.top, 0);
      expect(bars[1].withoutCue!.top, 50);
      expect(bars[1].withCue, isNull);
    });

    test('oldest on the left, each in its own slot', () {
      final bars = _painter([
        _point(1, 2, 2),
        _point(2, 2, 2),
        _point(3, 2, 2),
      ]).barsFor(size);
      expect(bars[0].withoutCue!.left, lessThan(bars[1].withoutCue!.left));
      expect(bars[1].withoutCue!.right, lessThan(bars[2].withoutCue!.left));
    });

    test('a bar is as wide with 2 entries as with $historyChartEntries', () {
      double width(int n) => _painter([
        for (var i = 1; i <= n; i++) _point(i, 1, 1),
      ]).barsFor(size).first.withoutCue!.width;
      expect(width(2), width(historyChartEntries));
      expect(
        width(historyChartEntries),
        lessThanOrEqualTo(HistoryChartPainter.maxBarWidth),
      );
    });

    test('an entry with every rep cued has no solid part; one with no reps '
        'has no bar', () {
      final bars = _painter([_point(1, 0, 3), _point(2, 0, 0)]).barsFor(size);
      expect(bars[0].withoutCue, isNull);
      expect(bars[0].withCue!.top, 0);
      expect(bars[0].withCue!.bottom, 100);
      expect(bars[1].withoutCue, isNull);
      expect(bars[1].withCue, isNull);
    });

    testWidgets('the legend names both parts in counts-only words; the bars '
        'are one screen-reader item with the given label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HistoryChart(
              points: [_point(1, 6, 8)],
              semanticsLabel: 'Last run. 6 of 8 reps without a form cue.',
            ),
          ),
        ),
      );
      expect(find.text('Without a form cue'), findsOneWidget);
      expect(find.text('With a form cue'), findsOneWidget);
      // The scale says what it counts.
      expect(find.text('8 reps'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Last run. 6 of 8 reps without a form cue.'),
        findsOneWidget,
      );
      // The scale label is drawn, not read on its own.
      expect(find.bySemanticsLabel('8 reps'), findsNothing);
      handle.dispose();
    });
  });
}
