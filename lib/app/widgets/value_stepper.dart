import 'package:flutter/material.dart';

import '../accessible_layout.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// One dose line of a sheet (D54, D52): a label, then − value +.
///
/// The value moves by [step] between [min] and [max]; at a limit that
/// button is disabled and greyed. Screen readers get the row as one
/// adjustable value ("Sets, 2") and each button by its own label
/// ([decreaseLabel], [increaseLabel]).
///
/// The limits come from the caller (D52's input limits); this widget only
/// keeps the value inside them.
class ValueStepper extends StatelessWidget {
  const ValueStepper({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.decreaseLabel,
    required this.increaseLabel,
    this.step = 1,
    this.format,
  }) : assert(min <= max),
       assert(step > 0);

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;

  /// Called with the new value, always within [min] and [max]. Null
  /// disables both buttons.
  final ValueChanged<int>? onChanged;

  /// e.g. "Fewer sets", "More sets".
  final String decreaseLabel;
  final String increaseLabel;

  /// How the value is shown and read, e.g. `(s) => '$s s'`. Defaults to the
  /// number.
  final String Function(int value)? format;

  String _text(int v) => format?.call(v) ?? '$v';

  int? get _lower => value > min ? (value - step).clamp(min, max) : null;
  int? get _higher => value < max ? (value + step).clamp(min, max) : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lower = onChanged == null ? null : _lower;
    final higher = onChanged == null ? null : _higher;
    // Large text: the label above, the − value + row under it, so neither
    // is squeezed off the side (NF-8).
    final stacked = actionsScrollWithContent(context);
    final labelText = ExcludeSemantics(
      child: Text(label, style: theme.textTheme.bodyMedium),
    );
    final valueText = ExcludeSemantics(
      child: Text(
        _text(value),
        key: const ValueKey('stepper-value'),
        textAlign: TextAlign.center,
        style: theme.textTheme.titleLarge?.withWeight(FontWeight.w400),
      ),
    );
    List<Widget> controls({bool expandValue = false}) => [
      _StepButton(
        key: const ValueKey('stepper-decrease'),
        icon: Icons.remove,
        label: decreaseLabel,
        onPressed: lower == null ? null : () => onChanged!(lower),
      ),
      if (expandValue)
        Expanded(child: valueText)
      else
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 64),
          child: valueText,
        ),
      _StepButton(
        key: const ValueKey('stepper-increase'),
        icon: Icons.add,
        label: increaseLabel,
        onPressed: higher == null ? null : () => onChanged!(higher),
      ),
    ];
    return Semantics(
      container: true,
      label: label,
      value: _text(value),
      increasedValue: higher == null ? null : _text(higher),
      decreasedValue: lower == null ? null : _text(lower),
      onIncrease: higher == null ? null : () => onChanged!(higher),
      onDecrease: lower == null ? null : () => onChanged!(lower),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: stacked
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.s),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    labelText,
                    Row(children: controls(expandValue: true)),
                  ],
                ),
              )
            : Row(
                children: [
                  Expanded(child: labelText),
                  ...controls(),
                ],
              ),
      ),
    );
  }
}

/// A 44 pt round button with a control border; its tap area is padded to
/// the 48 pt target.
class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  static const size = 44.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      icon: Icon(icon, size: Sizes.icon),
      style: IconButton.styleFrom(
        fixedSize: const Size(size, size),
        minimumSize: const Size(size, size),
        tapTargetSize: MaterialTapTargetSize.padded,
        backgroundColor: scheme.surface,
        disabledBackgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        disabledForegroundColor: colors.line,
        shape: const CircleBorder(),
        side: BorderSide(
          color: onPressed == null ? colors.line : colors.outlineStrong,
        ),
      ),
    );
  }
}
