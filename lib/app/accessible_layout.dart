/// Shared pieces that keep screens usable with a screen reader and with large
/// text (NF-8).
library;

import 'package:flutter/material.dart';

/// Whether a page's buttons and banners should scroll with its text instead of
/// staying pinned: pinned, they leave little or no room for what they act on.
///
/// The standard iOS text sizes go up to about 1.35 times the default and keep
/// the pinned layout; the larger accessibility sizes start around 1.6.
bool actionsScrollWithContent(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(100) > 140;

/// The title of a page: read as a heading by screen readers. It grows with the
/// text size up to twice the default; beyond that a large title leaves little
/// room for the text under it, which keeps growing.
class ScreenHeading extends StatelessWidget {
  const ScreenHeading(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
    // Its own node: otherwise the text next to it is read as one heading.
    container: true,
    header: true,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: Text(text, style: style),
    ),
  );
}

/// An app-bar title that shrinks to fit rather than being cut off with an
/// ellipsis. Shrinking is intended: the app bar has one line of fixed height.
class AppBarTitle extends StatelessWidget {
  const AppBarTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}
