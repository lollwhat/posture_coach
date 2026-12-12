import 'dart:ui' show PathMetric;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The set summary's rep row (D44), also for History (M10): one marker per
/// rep, in order, each with its rep number.
///
/// A rep with no form cue is a filled blue pill (D54); a rep with a form
/// cue is a dashed amber outline with an amber number. Fill versus dashed
/// outline is the shape cue, so colour is not the only difference
/// (principle 2). Neither style means good or bad: the row only says
/// where a form cue was given.
///
/// Screen readers get one text alternative for the whole row
/// ([repRowSemantics]), not one stop per marker.
class RepRowView extends StatelessWidget {
  const RepRowView({super.key, required this.row});

  final RepRow row;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: repRowSemantics(row),
    child: ExcludeSemantics(
      child: Wrap(
        spacing: Spacing.xs,
        runSpacing: Spacing.xs + 2,
        children: [for (final m in row.markers) RepMarkerPill(marker: m)],
      ),
    ),
  );
}

/// One marker of a [RepRowView].
class RepMarkerPill extends StatelessWidget {
  RepMarkerPill({required this.marker})
    : super(key: ValueKey('rep-marker-${marker.number}'));

  final RepMarker marker;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final style = Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: marker.cued ? colors.cueMarkerText : colors.onAccent)
        .withWeight(FontWeight.w600);
    final label = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.xs,
        vertical: Spacing.xs,
      ),
      child: Text('${marker.number}', style: style),
    );
    // Ten markers fit a 350 pt row. Larger labels grow and wrap.
    const constraints = BoxConstraints(minWidth: 31, minHeight: 31);
    if (marker.cued) {
      return CustomPaint(
        painter: _DashedPillPainter(colors.cueMarkerLine),
        child: ConstrainedBox(
          constraints: constraints,
          child: Center(widthFactor: 1, heightFactor: 1, child: label),
        ),
      );
    }
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.accent,
        shape: const StadiumBorder(),
      ),
      child: ConstrainedBox(
        constraints: constraints,
        child: Center(widthFactor: 1, heightFactor: 1, child: label),
      ),
    );
  }
}

class _DashedPillPainter extends CustomPainter {
  const _DashedPillPainter(
    this.color, {
    this.stroke = 2,
    this.dash = 4,
    this.gap = 3,
  });

  final Color color;
  final double dash;
  final double gap;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide <= stroke) return;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    for (final PathMetric metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPillPainter old) =>
      old.color != color ||
      old.stroke != stroke ||
      old.dash != dash ||
      old.gap != gap;
}

/// The compact rep bar of the summaries and History (D54 mockups): one
/// solid blue part for reps without a form cue and one dashed amber outline
/// for reps with one, each as wide as its share of the reps. Solid against
/// dashed is the shape cue.
///
/// Draw it on white: the amber outline reaches 3:1 on white but not on the
/// grey row. One text alternative for the bar ([repBarSemantics]).
class RepBar extends StatelessWidget {
  const RepBar({
    super.key,
    required this.withoutCue,
    required this.withCue,
    this.height = 6,
  }) : assert(withoutCue >= 0 && withCue >= 0);

  final int withoutCue;
  final int withCue;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final radius = BorderRadius.circular(height / 2);
    return Semantics(
      container: true,
      image: true,
      label: repBarSemantics(withoutCue: withoutCue, withCue: withCue),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (withoutCue > 0)
              Expanded(
                flex: withoutCue,
                child: DecoratedBox(
                  key: const ValueKey('rep-bar-without-cue'),
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: radius,
                  ),
                ),
              ),
            if (withoutCue > 0 && withCue > 0) const SizedBox(width: 2),
            if (withCue > 0)
              Expanded(
                flex: withCue,
                child: CustomPaint(
                  key: const ValueKey('rep-bar-with-cue'),
                  painter: _DashedPillPainter(
                    colors.cueMarkerLine,
                    stroke: Strokes.cueDash,
                    dash: 3,
                    gap: 2,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "22 reps without a form cue, 2 with one" (D54 mockups). Counts only.
String repBarSemantics({required int withoutCue, required int withCue}) {
  if (withoutCue + withCue == 0) return 'No reps';
  final without =
      '$withoutCue ${withoutCue == 1 ? 'rep' : 'reps'} without a form cue';
  if (withCue == 0) return without;
  if (withoutCue == 0) {
    return '$withCue ${withCue == 1 ? 'rep' : 'reps'} with a form cue';
  }
  return '$without, $withCue with one';
}

/// One sentence for the whole row: how many reps, and which had a form
/// cue. E.g. "10 reps. Form cue on reps 6 and 7." Never grades a rep.
String repRowSemantics(RepRow row) {
  final n = row.total;
  final reps = '$n ${n == 1 ? 'rep' : 'reps'}.';
  final cued = [
    for (final m in row.markers)
      if (m.cued) m.number,
  ];
  if (cued.isEmpty) return '$reps No form cues.';
  return '$reps Form cue on ${cued.length == 1 ? 'rep' : 'reps'} '
      '${joinNumbers(cued)}.';
}

/// "6", "6 and 7", "1, 6 and 7".
String joinNumbers(List<int> numbers) => switch (numbers) {
  [] => '',
  [final a] => '$a',
  _ => '${numbers.take(numbers.length - 1).join(', ')} and ${numbers.last}',
};

/// "8 of 10 reps without a form cue" (D44). Counts, never a grade.
String repRowTotalText(RepRow row) =>
    '${row.withoutCue} of ${row.total} '
    '${row.total == 1 ? 'rep' : 'reps'} without a form cue';

/// "6, 7: Elbows uneven" (D44): the cued reps with their history label.
String cuedRepsText(CuedReps cued) => '${cued.reps.join(', ')}: ${cued.label}';
