import 'dart:ui' show PathMetric;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The set summary's rep row (D44), also for History (M10): one marker per
/// rep, in order, each with its rep number.
///
/// A rep with no form cue is a filled near-black pill; a rep with a form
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
        spacing: Spacing.xs + 2,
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
    final scheme = Theme.of(context).colorScheme;
    final colors = CoachColors.of(context);
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: marker.cued ? colors.cueMarkerText : scheme.surface,
      fontWeight: FontWeight.w600,
    );
    final label = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.s,
        vertical: Spacing.xs,
      ),
      child: Text('${marker.number}', style: style),
    );
    final constraints = const BoxConstraints(minWidth: 36, minHeight: 28);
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
        color: scheme.onSurface,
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
  const _DashedPillPainter(this.color);

  final Color color;

  static const _dash = 4.0;
  static const _gap = 3.0;
  static const _stroke = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(rect.height)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    for (final PathMetric metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + _dash), paint);
        d += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPillPainter old) => old.color != color;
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
