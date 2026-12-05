import 'package:flutter/material.dart';

import '../accessible_layout.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// One option of a [ChoiceGroup].
class Choice<T> {
  const Choice(this.value, this.label);

  final T value;
  final String label;
}

/// A single choice among a few pills (set offer, "How did that feel?").
///
/// The selected pill is near-black and carries a tick, so the selection is
/// not shown by fill alone (principle 2): the tick is the shape cue. It is
/// announced as a selected button. The pills share one row; with large text they stack.
class ChoiceGroup<T> extends StatelessWidget {
  const ChoiceGroup({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
  });

  final List<Choice<T>> choices;
  final T? selected;
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final pills = [
      for (final c in choices)
        _ChoicePill(
          label: c.label,
          selected: c.value == selected,
          onTap: onSelected == null ? null : () => onSelected!(c.value),
        ),
    ];
    if (actionsScrollWithContent(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, p) in pills.indexed) ...[
            if (i > 0) const SizedBox(height: Spacing.s),
            p,
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, p) in pills.indexed) ...[
          if (i > 0) const SizedBox(width: Spacing.s),
          Expanded(child: p),
        ],
      ],
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? colors.onChoiceSelected : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('choice-$label'),
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Ink(
            decoration: ShapeDecoration(
              color: selected ? colors.choiceSelected : null,
              shape: StadiumBorder(
                side: selected
                    ? BorderSide.none
                    : BorderSide(color: colors.outlineStrong),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.minTapTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.m,
                  vertical: Spacing.s,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (selected) ...[
                      Icon(Icons.check, size: 18, color: fg),
                      const SizedBox(width: Spacing.xs),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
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
    );
  }
}
