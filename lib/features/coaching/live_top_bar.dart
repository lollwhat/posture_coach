import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import 'privacy_mode.dart';

/// The live step's top bar (visual design spec section 4): Stop on the
/// left, the privacy toggle ("Skeleton only") on the right, over the camera
/// picture or the privacy cover.
///
/// Stop is a white pill with an icon and the word, readable from 2 m
/// (developer's decision, 6 Dec). It ends the set the way Finish did:
/// the set summary, or the other side of a per-side exercise.
///
/// At large text the two wrap onto two rows rather than squeeze (NF-8).
class LiveTopBar extends StatelessWidget {
  const LiveTopBar({
    super.key,
    required this.onStop,
    required this.privacyOn,
    required this.onPrivacyChanged,
  });

  final VoidCallback onStop;
  final bool privacyOn;
  final ValueChanged<bool> onPrivacyChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Spacing.s,
      runSpacing: Spacing.s,
      children: [
        FilledButton.icon(
          key: const Key('live-stop'),
          onPressed: onStop,
          style: FilledButton.styleFrom(
            backgroundColor: scheme.surface,
            foregroundColor: scheme.onSurface,
            padding: const EdgeInsets.symmetric(
              horizontal: Spacing.l,
              vertical: Spacing.m,
            ),
          ),
          icon: const Icon(Icons.close, size: 18),
          label: const Text('Stop'),
        ),
        PrivacyToggle(on: privacyOn, onChanged: onPrivacyChanged),
      ],
    );
  }
}
