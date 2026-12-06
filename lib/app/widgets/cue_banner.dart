import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// What a [CueBanner] says: a form cue, or a framing, paused or
/// upside-down prompt. The dot beside the text tells them apart by colour
/// and icon; the words do the rest ("Paused. …").
enum CueBannerKind {
  /// A form cue (FC-4, FC-5): amber speaker dot, the form-cue colour. Never
  /// red (no grading colours, visual design spec principle 1).
  formCue,

  /// A framing, paused or upside-down prompt (PP-2, PP-5): near-black
  /// information dot.
  prompt,
}

/// The live step's cue card (visual design spec section 4): a solid white
/// card over the camera picture or the privacy cover, so the text keeps its
/// contrast over a bright picture. The text is never cut short: at large
/// text sizes it wraps, and the live step scrolls if it runs out of room
/// (NF-8, M11 PR 2).
///
/// Not a live region: the app already speaks every cue and prompt, so a
/// screen reader announcing it too would talk over the voice.
class CueBanner extends StatelessWidget {
  const CueBanner({super.key, required this.text, required this.kind});

  final String text;
  final CueBannerKind kind;

  /// Diameter of the dot beside the text.
  static const dotSize = 32.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = CoachColors.of(context);
    final (dot, onDot, icon) = switch (kind) {
      CueBannerKind.formCue => (
        colors.cueMarker,
        colors.onCueMarker,
        Icons.volume_up_outlined,
      ),
      CueBannerKind.prompt => (
        colors.choiceSelected,
        colors.onChoiceSelected,
        Icons.info_outline,
      ),
    };
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(Radii.card),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.l,
            vertical: 14,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Container(
                  key: const Key('cue-banner-dot'),
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                  child: Icon(icon, size: 18, color: onDot),
                ),
              ),
              const SizedBox(width: Spacing.m),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
