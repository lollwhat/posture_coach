import 'package:flutter/material.dart';

import '../accessible_layout.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'movement_frame.dart';

/// A compact routine row or a featured exercise with a larger movement
/// illustration. Both use the same title, details and disclosure control.
///
/// The whole row is one button for screen readers, read as its [title],
/// [subtitle] and [detail] in order.
class FigureListRow extends StatelessWidget {
  const FigureListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleSpoken,
    this.detail,
    this.detailSpoken,
    this.figure,
    this.featured = false,
    this.trailing,
    this.onTap,
    this.semanticsHint,
  });

  /// The exercise or routine name.
  final String title;

  /// Second line, e.g. the dose and camera view.
  final String? subtitle;

  /// [subtitle] as a screen reader reads it, e.g. with commas for the
  /// "·" dividers; [subtitle] when null.
  final String? subtitleSpoken;

  /// Third line, e.g. "Last time: …" (HO-1).
  final String? detail;

  /// [detail] as a screen reader reads it; [detail] when null.
  final String? detailSpoken;

  /// Drawn in a white tile, e.g. a [PoseFigure] sized [figureTileSize]
  /// minus padding. No tile when null.
  final Widget? figure;

  /// The library gives the movement more room than a saved routine row.
  final bool featured;

  /// Replaces the chevron, e.g. a camera-view badge.
  final Widget? trailing;

  final VoidCallback? onTap;

  /// What a tap does, for screen readers ("Opens the exercise").
  final String? semanticsHint;

  /// Side of the white figure tile.
  static const figureTileSize = 56.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final theme = Theme.of(context);
    final serif = SerifText.of(context);
    final wide =
        featured &&
        MediaQuery.sizeOf(context).width >= Sizes.regularPhoneWidth &&
        !actionsScrollWithContent(context);
    // Secondary, not muted, for both small lines: muted text is below
    // 4.5:1 on the grey row.
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Semantics(
      container: true,
      button: onTap != null,
      hint: semanticsHint,
      child: Material(
        color: featured ? theme.colorScheme.surface : colors.row,
        shape: RoundedRectangleBorder(
          side: featured
              ? BorderSide(color: colors.dividerStrong)
              : BorderSide.none,
          borderRadius: BorderRadius.circular(
            featured ? Radii.card : Radii.row,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                figure == null ? Spacing.l : Spacing.s,
                featured ? Spacing.l : Spacing.s,
                Spacing.m,
                featured ? Spacing.l : Spacing.s,
              ),
              child: Row(
                children: [
                  if (figure case final f?) ...[
                    ExcludeSemantics(
                      child: featured
                          ? MovementFrame(
                              key: const ValueKey('figure-tile'),
                              size: wide ? 100 : 64,
                              child: f,
                            )
                          : Container(
                              key: const ValueKey('figure-tile'),
                              width: figureTileSize,
                              height: figureTileSize,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(Radii.tile),
                              ),
                              alignment: Alignment.center,
                              child: f,
                            ),
                    ),
                    const SizedBox(width: Spacing.m),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: featured
                              ? theme.textTheme.titleLarge?.withWeight(
                                  FontWeight.w700,
                                )
                              : serif.item,
                        ),
                        if (subtitle case final s?) ...[
                          const SizedBox(height: 2),
                          Text(s, style: small, semanticsLabel: subtitleSpoken),
                        ],
                        if (detail case final d?) ...[
                          const SizedBox(height: Spacing.xs),
                          Text(d, style: small, semanticsLabel: detailSpoken),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: Spacing.m),
                  trailing ?? const ChevronCircle(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The chevron in a tinted circle at the end of a row. Decorative: the row
/// itself is the button.
class ChevronCircle extends StatelessWidget {
  const ChevronCircle({super.key, this.icon = Icons.chevron_right});

  final IconData icon;

  static const size = 32.0;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.accentTint,
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: Sizes.icon, color: colors.accent),
      ),
    );
  }
}
