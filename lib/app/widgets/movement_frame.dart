import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A static backdrop for a demonstration, still pose or introductory icon.
/// The two open arcs frame the subject without implying a progress value.
/// The child owns its semantics and its actual drawing bounds.
class MovementFrame extends StatelessWidget {
  const MovementFrame({
    super.key,
    required this.size,
    required this.child,
    this.onTint = false,
  });

  final double size;
  final Widget child;
  final bool onTint;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _Arcs(
          onTint ? Theme.of(context).colorScheme.surface : colors.accentTint,
          colors.accent,
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _Arcs extends CustomPainter {
  const _Arcs(this.fill, this.accent);

  final Color fill;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final center = size.center(Offset.zero);
    final paint = Paint()..color = fill;
    canvas.drawCircle(center, side * .43, paint);

    // Two static sweeps, with the stronger stroke on the outside.
    paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final start in [-1.4, 1.74]) {
      paint
        ..strokeWidth = side * .014
        ..color = accent.withValues(alpha: .23);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: side * .43),
        start,
        1.82,
        false,
        paint,
      );
      paint
        ..strokeWidth = side * .025
        ..color = accent;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: side * .485),
        start + .28,
        .88,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Arcs oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.accent != accent;
}
