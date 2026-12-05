import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The one main action on a screen (Start, Done): teal-blue pill, 56 pt
/// tall, full width. The label is always text, never only an icon.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(Sizes.primaryButtonHeight),
        textStyle: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontSize: 17),
      ),
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}

/// A secondary pill button, at least 44 pt tall. [outlined] is the quieter
/// choice of a pair (Keep 1 set, Delete all my data); otherwise it is the
/// near-black pill (Do 2 sets).
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.outlined = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool outlined;

  /// Full width; `false` sizes it to its label.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final child = Text(label, textAlign: TextAlign.center);
    final button = outlined
        ? OutlinedButton(onPressed: onPressed, child: child)
        : FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.choiceSelected,
              foregroundColor: colors.onChoiceSelected,
            ),
            onPressed: onPressed,
            child: child,
          );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
