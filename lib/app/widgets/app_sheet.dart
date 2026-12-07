import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'buttons.dart';

/// The bottom sheet frame (D54; the dose sheet): white, rounded top
/// corners, a handle, a serif title with an optional quiet action beside
/// it (Reset), a line under it, the [child], and a black main button.
///
/// The sheet is as tall as its content. When that does not fit (large
/// text, small phones) the whole sheet scrolls, button included, so it
/// never clips.
class AppSheet extends StatelessWidget {
  const AppSheet({
    super.key,
    required this.title,
    required this.child,
    required this.primaryLabel,
    required this.onPrimary,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  /// The quiet action next to the title, e.g. "Reset".
  final String? actionLabel;
  final VoidCallback? onAction;

  /// The main button, e.g. "Done".
  final String primaryLabel;
  final VoidCallback? onPrimary;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final theme = Theme.of(context);
    final serif = SerifText.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Material(
      color: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.large)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Spacing.screen,
          Spacing.s,
          Spacing.screen,
          Spacing.l + bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                key: const ValueKey('sheet-handle'),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: Spacing.l),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    namesRoute: true,
                    child: Text(title, style: serif.nameSmall),
                  ),
                ),
                if (actionLabel case final a?)
                  TextButton(onPressed: onAction, child: Text(a)),
              ],
            ),
            if (subtitle case final s?) ...[
              const SizedBox(height: Spacing.xs),
              Text(
                s,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: Spacing.m),
            child,
            const SizedBox(height: Spacing.l),
            PrimaryButton(label: primaryLabel, onPressed: onPrimary),
          ],
        ),
      ),
    );
  }
}

/// Shows [builder]'s [AppSheet] as a modal bottom sheet over the D54 scrim.
/// It can grow to the full height, so large text scrolls inside it.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: builder,
);

/// Rows of a sheet or card, with the thin dividers between them.
class DividedRows extends StatelessWidget {
  const DividedRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) Divider(color: colors.divider),
          c,
        ],
      ],
    );
  }
}
