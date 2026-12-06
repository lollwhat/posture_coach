import 'package:flutter/material.dart';

import '../accessible_layout.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'buttons.dart';
import 'info_chip.dart';

/// A body part on home (M8): a header that expands to its exercise cards.
/// The header is one button that screen readers announce as expanded or
/// collapsed.
class BodyPartCard extends StatefulWidget {
  const BodyPartCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.children,
    this.initiallyExpanded = false,
  });

  final String title;

  /// For example "1 exercise".
  final String subtitle;
  final IconData icon;

  /// Usually [ExerciseCard]s.
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  State<BodyPartCard> createState() => _BodyPartCardState();
}

class _BodyPartCardState extends State<BodyPartCard> {
  /// Kept in [PageStorage] (under the card's key, if it is a
  /// [PageStorageKey]), so a card scrolled out of a lazy list and built
  /// again keeps its state, as [ExpansionTile] does.
  late bool _expanded =
      PageStorage.maybeOf(context)?.readState(context) as bool? ??
      widget.initiallyExpanded;

  void _toggle() {
    setState(() => _expanded = !_expanded);
    PageStorage.maybeOf(context)?.writeState(context, _expanded);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CoachColors.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _expanded,
              child: InkWell(
                key: const ValueKey('body-part-header'),
                borderRadius: BorderRadius.circular(Radii.tile),
                onTap: _toggle,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: Sizes.minTapTarget,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: Sizes.iconTile,
                        height: Sizes.iconTile,
                        decoration: BoxDecoration(
                          color: _expanded
                              ? scheme.primary
                              : colors.surfaceMuted,
                          borderRadius: BorderRadius.circular(Radii.tile),
                        ),
                        child: Icon(
                          widget.icon,
                          color: _expanded
                              ? scheme.onPrimary
                              : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: Spacing.m + 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: theme.textTheme.titleMedium,
                            ),
                            Text(
                              widget.subtitle,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: reduceMotion ? Duration.zero : Motion.expand,
              curve: Motion.expandCurve,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: Spacing.m),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, c) in widget.children.indexed) ...[
                            if (i > 0) const SizedBox(height: Spacing.s),
                            c,
                          ],
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

/// An exercise on home (M8): name, dosage and camera view. The whole card
/// is one link, read as one item.
class ExerciseCard extends StatelessWidget {
  const ExerciseCard({
    super.key,
    required this.name,
    required this.dosage,
    required this.cameraView,
    this.lastTime,
    this.lastTimeSpoken,
    required this.onTap,
  });

  final String name;

  /// For example "10 reps each leg".
  final String dosage;

  /// For example "Side view".
  final String cameraView;

  /// The "Last time" line (HO-1), shown under the chips, for example "Last
  /// time: 6 Dec · 9 of 10 reps without a form cue". Null shows no line.
  final String? lastTime;

  /// [lastTime] as a screen reader should say it, when the printed form has
  /// a symbol it would read out; defaults to [lastTime].
  final String? lastTimeSpoken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CoachColors.of(context);
    return Semantics(
      link: true,
      label: [
        '$name.',
        '$dosage.',
        '$cameraView.',
        if (lastTime != null) '${lastTimeSpoken ?? lastTime}.',
      ].join(' '),
      // Keeps the tap action on the merged node: excluding the subtree
      // would drop the InkWell's.
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(Radii.tile),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.tile),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.l),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: Spacing.s),
                      Wrap(
                        spacing: Spacing.s - 2,
                        runSpacing: Spacing.s - 2,
                        children: [
                          InfoChip(label: dosage),
                          InfoChip(label: cameraView),
                        ],
                      ),
                      if (lastTime case final line?) ...[
                        const SizedBox(height: Spacing.s),
                        Text(line, style: theme.textTheme.bodySmall),
                      ],
                    ],
                  ),
                ),
                // Decorative; at the large accessibility text sizes the
                // text needs its width more (NF-8).
                if (!actionsScrollWithContent(context)) ...[
                  const SizedBox(width: Spacing.m),
                  Container(
                    width: Sizes.minTapTarget,
                    height: Sizes.minTapTarget,
                    decoration: BoxDecoration(
                      color: colors.choiceSelected,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_outward,
                      size: 18,
                      color: colors.onChoiceSelected,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The set offer on the exercise screen (M8): one sentence and two
/// buttons. The quieter choice is outlined, the offered one near-black.
class SetOfferCard extends StatelessWidget {
  const SetOfferCard({
    super.key,
    required this.message,
    required this.keepLabel,
    required this.onKeep,
    required this.acceptLabel,
    required this.onAccept,
  });

  final String message;
  final String keepLabel;
  final VoidCallback? onKeep;
  final String acceptLabel;
  final VoidCallback? onAccept;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final keep = SecondaryButton(
      label: keepLabel,
      onPressed: onKeep,
      outlined: true,
    );
    final accept = SecondaryButton(label: acceptLabel, onPressed: onAccept);
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: Spacing.m),
            if (actionsScrollWithContent(context)) ...[
              accept,
              const SizedBox(height: Spacing.s),
              keep,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: keep),
                  const SizedBox(width: Spacing.s),
                  Expanded(child: accept),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
