import 'package:flutter/material.dart';

import '../accessible_layout.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// A white page of text with one main action (D54, U3): the disclaimer,
/// About, the camera-privacy note, the setup step and the camera-denied
/// step. A heading, [children] (usually [NoteRow]s), and [action] pinned
/// at the bottom.
///
/// Everything above the action scrolls, so large text fits on a small
/// phone (NF-8). With [actionScrollsAtLargeText], the action scrolls with
/// the text at the accessibility text sizes instead of staying pinned
/// ([actionsScrollWithContent]), so it is read and reached last.
class NotePage extends StatelessWidget {
  const NotePage({
    super.key,
    required this.heading,
    required this.children,
    this.action,
    this.appBarTitle,
    this.showAppBar = true,
    this.actionScrollsAtLargeText = false,
  });

  /// The page's heading, read as a heading by screen readers.
  final String heading;

  final List<Widget> children;

  /// Usually a [PrimaryButton]. Nothing pinned when null.
  final Widget? action;

  /// The app bar's title; none when null.
  final String? appBarTitle;

  /// False for a page with nothing to go back to (the disclaimer).
  final bool showAppBar;

  /// The disclaimer: its accept button comes after the advice it accepts.
  final bool actionScrollsAtLargeText;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scrollAction =
        actionScrollsAtLargeText && actionsScrollWithContent(context);
    return Scaffold(
      appBar: showAppBar
          ? AppBar(
              title: appBarTitle == null ? null : AppBarTitle(appBarTitle!),
            )
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.screen,
            0,
            Spacing.screen,
            Spacing.l,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.only(
                    top: showAppBar ? Spacing.s : Spacing.xl,
                  ),
                  children: [
                    ScreenHeading(heading, style: text.headlineMedium),
                    const SizedBox(height: Spacing.l),
                    ...children,
                    if (scrollAction && action != null) ...[
                      const SizedBox(height: Spacing.xl),
                      action!,
                    ],
                  ],
                ),
              ),
              if (!scrollAction && action != null) ...[
                const SizedBox(height: Spacing.m),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One fact or piece of advice on a [NotePage]: full-contrast text in a
/// grey row (D54), with an optional icon that screen readers skip. Not a
/// button. Safety text keeps full contrast here (visual spec principle 5).
class NoteRow extends StatelessWidget {
  const NoteRow({
    super.key,
    required this.text,
    this.icon,
    this.textKey,
    this.emphasis = false,
  });

  final String text;
  final IconData? icon;

  /// Key for the [Text], for tests that look it up.
  final Key? textKey;

  /// A short fact in the title style (setup step) rather than body text.
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CoachColors.of(context);
    final ink = theme.colorScheme.onSurface;
    final style =
        (emphasis ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge)
            ?.copyWith(color: ink);
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.s),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.row,
          borderRadius: BorderRadius.circular(Radii.row),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.l,
            vertical: Spacing.m + 2,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon case final i?) ...[
                ExcludeSemantics(
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(i, size: 20, color: colors.accent),
                  ),
                ),
                const SizedBox(width: Spacing.m),
              ],
              Expanded(
                child: Padding(
                  // Lines the first line of text up with the icon's centre.
                  padding: EdgeInsets.only(top: icon == null ? 0 : 4),
                  child: Text(text, key: textKey, style: style),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small section heading inside a [NotePage] ("Credits", "To turn it
/// on:"), read as a heading.
class NoteSectionHeading extends StatelessWidget {
  const NoteSectionHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Spacing.m, bottom: Spacing.s),
    child: Semantics(
      container: true,
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

/// Body text on a [NotePage], at full contrast.
class NoteText extends StatelessWidget {
  const NoteText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      child: Text(
        text,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurface,
        ),
      ),
    );
  }
}
