import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// A small outlined pill (camera view, dosage). 44 pt tall when tappable.
class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.label, this.icon, this.onTap});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final style = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: colors.inkSecondary);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: colors.inkSecondary),
            const SizedBox(width: Spacing.xs),
          ],
          Flexible(child: Text(label, style: style)),
        ],
      ),
    );
    final shape = StadiumBorder(side: BorderSide(color: colors.outlineStrong));
    if (onTap == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(shape: shape),
        child: content,
      );
    }
    return Material(
      type: MaterialType.transparency,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Sizes.minTapTarget),
          child: Center(widthFactor: 1, child: content),
        ),
      ),
    );
  }
}
