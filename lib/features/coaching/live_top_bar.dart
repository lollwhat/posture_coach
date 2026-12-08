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
/// In a routine run, Pause sits next to Stop (R3): it opens the pause
/// sheet (Resume, Skip this exercise, End routine) and the camera stops.
///
/// At large text they wrap onto more rows rather than squeeze (NF-8).
class LiveTopBar extends StatelessWidget {
  const LiveTopBar({
    super.key,
    required this.onStop,
    required this.privacyOn,
    required this.onPrivacyChanged,
    this.onPause,
  });

  final VoidCallback onStop;

  /// Shows the Pause button when given.
  final VoidCallback? onPause;
  final bool privacyOn;
  final ValueChanged<bool> onPrivacyChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = FilledButton.styleFrom(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.l,
        vertical: Spacing.m,
      ),
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Spacing.s,
      runSpacing: Spacing.s,
      children: [
        FilledButton.icon(
          key: const Key('live-stop'),
          onPressed: onStop,
          style: style,
          icon: const Icon(Icons.close, size: 18),
          label: const Text('Stop'),
        ),
        if (onPause case final pause?)
          FilledButton.icon(
            key: const Key('live-pause'),
            onPressed: pause,
            style: style,
            icon: const Icon(Icons.pause, size: 18),
            label: const Text('Pause'),
          ),
        PrivacyToggle(on: privacyOn, onChanged: onPrivacyChanged),
      ],
    );
  }
}
