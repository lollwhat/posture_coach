import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'choice_group.dart' show Choice;

/// A two- or three-way toggle on a grey track (D54; History's Routines and
/// Exercises). The selected segment is white with a tick and a heavier
/// label, so selection is never shown by colour alone (principle 2). Each
/// segment is announced as a selected or unselected button in a group.
///
/// The track is 48 pt tall and each segment's tap area is its whole half
/// of it, track padding included, so every segment meets the tap target.
class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
    this.semanticsLabel,
  });

  final List<Choice<T>> segments;
  final T selected;
  final ValueChanged<T>? onSelected;

  /// What the group chooses, e.g. "Show".
  final String? semanticsLabel;

  static const _padding = 4.0;
  static const _segmentHeight = Sizes.minTapTarget - 2 * _padding;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: Container(
        decoration: ShapeDecoration(
          color: colors.row,
          shape: const StadiumBorder(),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in segments)
                Expanded(
                  child: _Segment(
                    label: s.label,
                    selected: s.value == selected,
                    onTap: onSelected == null
                        ? null
                        : () => onSelected!(s.value),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onSurface : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('segment-$label'),
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.all(SegmentedToggle._padding),
            child: Ink(
              decoration: ShapeDecoration(
                color: selected ? scheme.surface : null,
                shape: const StadiumBorder(),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: SegmentedToggle._segmentHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.s,
                    vertical: Spacing.xs,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (selected) ...[
                        Icon(
                          Icons.check,
                          size: Sizes.icon,
                          color: CoachColors.of(context).accent,
                        ),
                        const SizedBox(width: Spacing.xs),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: fg, fontSize: 14)
                              .withWeight(
                                selected ? FontWeight.w500 : FontWeight.w400,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
