import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// `RepCounter` from the visual design spec (section 4; named
/// `RepCounterView` because coach_core has a `RepCounter`): the live rep
/// count in Manrope inside a teal ring that fills toward the target,
/// with "of 10" under it.
///
/// The count does not grow with the system text size (it is already
/// 56 pt; developer's decision, 6 Dec); "of 10" does, and the ring grows to
/// hold it, up to the screen's width less padding; past that "of 10" goes
/// under the ring. The ring's inside is the opaque camera colour, so the count
/// keeps its contrast over a bright picture.
///
/// A screen reader hears one label, "4 of 10 reps"; for reps it is a live
/// region, so a new rep is announced. A hold is not: it would announce
/// every second.
class RepCounterView extends StatelessWidget {
  /// A rep count: [count] done of [target] (no target: no ring fill).
  RepCounterView.reps({
    super.key,
    required int count,
    int? target,
    required this.active,
    this.valueKey,
  }) : _count = count,
       value = '$count',
       sub = target == null ? 'reps' : 'of $target',
       progress = target == null || target <= 0
           ? null
           : (count / target).clamp(0.0, 1.0),
       label = target == null ? '$count reps' : '$count of $target reps',
       liveRegion = true;

  /// A hold: [seconds] held of [targetSeconds].
  RepCounterView.hold({
    super.key,
    required int seconds,
    int? targetSeconds,
    required this.active,
    this.valueKey,
  }) : _count = null,
       value = clock(seconds),
       sub = targetSeconds == null ? 'held' : 'of ${clock(targetSeconds)}',
       progress = targetSeconds == null || targetSeconds <= 0
           ? null
           : (seconds / targetSeconds).clamp(0.0, 1.0),
       label = targetSeconds == null
           ? '${clock(seconds)} held'
           : '${clock(seconds)} of ${clock(targetSeconds)} held',
       liveRegion = false;

  /// Whether counting is on: the count is white while coaching, muted while
  /// getting ready or paused.
  final bool active;

  /// Key on the count's [Text], for tests.
  final Key? valueKey;

  final int? _count;
  final String value;
  final String sub;

  /// How far the ring is filled, 0 to 1; null when there is no target.
  final double? progress;
  final String label;
  final bool liveRegion;

  /// Smallest ring diameter, at normal text size.
  static const minDiameter = 132.0;
  static const strokeWidth = 6.0;

  static String clock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final text = Theme.of(context).textTheme;
    final valueStyle = text.displayMedium!.copyWith(
      color: active ? colors.onCamera : colors.onCameraMuted,
    );
    final subStyle = text.labelMedium!.copyWith(color: colors.onCameraMuted);
    final scaler = MediaQuery.textScalerOf(context);
    // Measured as the Text widgets draw them: iOS Bold Text makes both
    // wider (fyp-reviewer).
    final bold = MediaQuery.boldTextOf(context)
        ? const TextStyle(fontWeight: FontWeight.bold)
        : null;
    final valueSize = _measure(
      value,
      valueStyle.merge(bold),
      TextScaler.noScaling,
    );
    final subSize = _measure(sub, subStyle.merge(bold), scaler);
    double ringFor(double w, double h) => math.max(
      minDiameter,
      // The content's corners stay inside the ring.
      math.sqrt(w * w + h * h) + 2 * strokeWidth + Spacing.s,
    );
    // The widest ring the live step has room for (screen less its padding).
    // If "of 10" does not fit inside it at a large text size, it goes under
    // the ring instead. Not a LayoutBuilder: the live step sizes this from
    // its intrinsic height.
    final room = MediaQuery.sizeOf(context).width - 2 * Spacing.xl;
    final both = ringFor(
      math.max(valueSize.width, subSize.width),
      valueSize.height + subSize.height,
    );
    final subInside = both <= room;
    final diameter = subInside
        ? both
        : ringFor(valueSize.width, valueSize.height);
    final subText = Text(
      sub,
      key: const Key('rep-counter-sub'),
      textAlign: TextAlign.center,
      style: subStyle,
    );
    final ring = SizedBox.square(
      key: const Key('rep-counter'),
      dimension: diameter,
      child: Stack(
        alignment: Alignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.camera,
              shape: BoxShape.circle,
            ),
            child: const SizedBox.expand(),
          ),
          SizedBox.expand(
            child: CircularProgressIndicator(
              key: const Key('rep-counter-ring'),
              value: progress ?? 0,
              strokeWidth: strokeWidth,
              strokeCap: StrokeCap.round,
              color: colors.overlayLine,
              backgroundColor: colors.onCameraMuted.withValues(alpha: 0.3),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CountChange(
                count: active ? _count : null,
                child: Text(
                  value,
                  key: valueKey,
                  textScaler: TextScaler.noScaling,
                  style: valueStyle,
                ),
              ),
              if (subInside) subText,
            ],
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      liveRegion: liveRegion,
      label: label,
      child: ExcludeSemantics(
        child: subInside
            ? ring
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ring,
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.camera,
                      borderRadius: BorderRadius.circular(Radii.tile),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.m,
                      ),
                      child: subText,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  static Size _measure(String s, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final size = painter.size;
    painter.dispose();
    return size;
  }
}

/// Start slightly inset and settle at the measured size. The ring, text
/// layout and live region update immediately, including during the pulse.
class _CountChange extends StatefulWidget {
  const _CountChange({required this.count, required this.child});
  final int? count;
  final Widget child;

  @override
  State<_CountChange> createState() => _CountChangeState();
}

class _CountChangeState extends State<_CountChange> {
  bool _animate = false;

  @override
  void didUpdateWidget(_CountChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.count;
    final after = widget.count;
    if (before == after) return;
    _animate = before != null && after != null && after > before;
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(widget.count),
      duration: Motion.expand,
      curve: Motion.expandCurve,
      tween: Tween(begin: _animate && !reduced ? 0.94 : 1, end: 1),
      builder: (_, scale, child) => Transform.scale(
        key: const Key('rep-counter-pulse'),
        scale: reduced ? 1 : scale,
        child: child,
      ),
      child: widget.child,
    );
  }
}
