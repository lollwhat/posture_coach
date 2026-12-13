import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// History's small stacked bar chart (M10, design spec section 4): one bar
/// per entry, oldest on the left. The solid teal part is reps without a
/// form cue; the dashed amber outline on top is reps with one. Solid versus
/// dashed is the shape cue, so colour is not the only difference. Bar
/// heights are rep counts on one scale, the most reps of any bar shown.
///
/// The bars are drawn only; screen readers get [semanticsLabel], which
/// lists each entry, and the legend below is plain text.
class HistoryChart extends StatelessWidget {
  const HistoryChart({
    super.key,
    required this.points,
    required this.semanticsLabel,
  });

  /// Oldest first.
  final List<HistoryChartPoint> points;

  /// The chart as text, one sentence per entry.
  final String semanticsLabel;

  static const _height = 88.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = CoachColors.of(context);
    final text = Theme.of(context).textTheme;
    final most = points.fold(0, (n, p) => math.max(n, p.total));
    final plot = SizedBox(
      height: _height,
      child: CustomPaint(
        painter: HistoryChartPainter(
          points: points,
          withoutCue: scheme.primary,
          withCue: colors.cueMarkerLine,
          baseline: scheme.outline,
        ),
      ),
    );
    final scale = Text(
      '$most ${most == 1 ? 'rep' : 'reps'}',
      style: text.labelSmall,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          label: semanticsLabel,
          child: ExcludeSemantics(
            // Leave room for all ten slots even with a three-digit scale.
            child: MediaQuery.textScalerOf(context).scale(12) > 18
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [scale, plot],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: plot),
                      const SizedBox(width: Spacing.s),
                      scale,
                    ],
                  ),
          ),
        ),
        const SizedBox(height: Spacing.s),
        ExcludeSemantics(
          child: Wrap(
            spacing: Spacing.l,
            runSpacing: Spacing.xs,
            children: [
              _LegendItem(
                swatch: _Swatch(color: scheme.primary, dashed: false),
                label: 'Without a form cue',
              ),
              _LegendItem(
                swatch: _Swatch(color: colors.cueMarkerLine, dashed: true),
                label: 'With a form cue',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.swatch, required this.label});

  final Widget swatch;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      swatch,
      const SizedBox(width: Spacing.xs + 2),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 14,
    height: 14,
    child: CustomPaint(painter: _SwatchPainter(color, dashed)),
  );
}

class _SwatchPainter extends CustomPainter {
  const _SwatchPainter(this.color, this.dashed);

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (dashed) {
      _dashedRect(canvas, rect, color);
    } else {
      canvas.drawRect(rect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter old) =>
      old.color != color || old.dashed != dashed;
}

/// Paints the bars of a [HistoryChart]. Public so tests can check what it
/// draws from its points.
class HistoryChartPainter extends CustomPainter {
  const HistoryChartPainter({
    required this.points,
    required this.withoutCue,
    required this.withCue,
    required this.baseline,
  });

  final List<HistoryChartPoint> points;
  final Color withoutCue;
  final Color withCue;
  final Color baseline;

  /// Bars always take a [historyChartEntries]-wide slot, so a bar is as wide
  /// with 2 entries as with 10.
  static const maxBarWidth = 22.0;

  /// The bar rectangles for [size]: the solid part (reps without a form
  /// cue) and the dashed part above it (reps with one), per point. A part
  /// with no reps is null.
  List<({Rect? withoutCue, Rect? withCue})> barsFor(Size size) {
    final most = points.fold(0, (n, p) => math.max(n, p.total));
    final slot = size.width / math.max(points.length, historyChartEntries);
    final width = math.min(maxBarWidth, slot * 0.6);
    final perRep = most == 0 ? 0.0 : size.height / most;
    return [
      for (final (i, p) in points.indexed)
        () {
          final left = slot * i + (slot - width) / 2;
          final solidTop = size.height - p.withoutCue * perRep;
          final top = solidTop - p.withCue * perRep;
          return (
            withoutCue: p.withoutCue == 0
                ? null
                : Rect.fromLTRB(left, solidTop, left + width, size.height),
            withCue: p.withCue == 0
                ? null
                : Rect.fromLTRB(left, top, left + width, solidTop),
          );
        }(),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      Paint()
        ..color = baseline
        ..strokeWidth = Strokes.outline,
    );
    final solid = Paint()..color = withoutCue;
    for (final bar in barsFor(size)) {
      if (bar.withoutCue case final r?) canvas.drawRect(r, solid);
      if (bar.withCue case final r?) _dashedRect(canvas, r, withCue);
    }
  }

  @override
  bool shouldRepaint(HistoryChartPainter old) =>
      old.points != points ||
      old.withoutCue != withoutCue ||
      old.withCue != withCue ||
      old.baseline != baseline;
}

/// A dashed outline just inside [rect].
void _dashedRect(Canvas canvas, Rect rect, Color color) {
  const stroke = 2.0;
  const dash = 4.0;
  const gap = 3.0;
  final inner = rect.deflate(stroke / 2);
  if (inner.isEmpty) {
    canvas.drawRect(rect, Paint()..color = color);
    return;
  }
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = stroke;
  for (final metric in (Path()..addRect(inner)).computeMetrics()) {
    var d = 0.0;
    while (d < metric.length) {
      canvas.drawPath(metric.extractPath(d, d + dash), paint);
      d += dash + gap;
    }
  }
}
