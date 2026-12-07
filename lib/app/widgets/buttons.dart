import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The one main action on a screen (Start, Done): the black pill (D54),
/// 52 pt tall, full width unless [expand] is false. The label is always
/// text; [icon] goes before it.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Full width; `false` sizes it to its label (or fills an [Expanded]).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final button = FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: colors.action,
        foregroundColor: colors.onAction,
        minimumSize: const Size(
          Sizes.primaryButtonHeight,
          Sizes.primaryButtonHeight,
        ),
      ),
      onPressed: onPressed,
      child: _Label(label: label, icon: icon),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// A secondary pill button (D54): grey with ink text (Skip, Add to
/// routine), or, with [outlined], white with a control border (End
/// routine, Delete all my data). 52 pt tall, or 48 when [compact].
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.outlined = false,
    this.expand = true,
    this.compact = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool outlined;

  /// Full width; `false` sizes it to its label.
  final bool expand;

  /// The smaller size for a header action (End routine): at least the tap
  /// target.
  final bool compact;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final height = compact ? Sizes.minTapTarget : Sizes.primaryButtonHeight;
    final child = _Label(label: label, icon: icon);
    final button = outlined
        ? OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: Size(height, height),
              textStyle: compact
                  ? null
                  : Theme.of(context).textTheme.labelLarge,
            ),
            onPressed: onPressed,
            child: child,
          )
        : FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.row,
              foregroundColor: scheme.onSurface,
              minimumSize: Size(height, height),
            ),
            onPressed: onPressed,
            child: child,
          );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.label, required this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Flexible(child: Text(label, textAlign: TextAlign.center));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final i?) ...[
          Icon(i, size: Sizes.icon),
          const SizedBox(width: Spacing.s),
        ],
        text,
      ],
    );
  }
}
