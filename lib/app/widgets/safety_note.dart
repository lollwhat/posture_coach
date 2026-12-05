import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Safety text: the disclaimer, the pain note, the camera privacy note.
///
/// Full-contrast body text, never greyed out, never collapsible
/// (principle 5). It has no expand or dismiss control on purpose.
class SafetyNote extends StatelessWidget {
  const SafetyNote({
    super.key,
    required this.text,
    this.title,
    this.icon = Icons.info_outline,
  });

  final String text;
  final String? title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(Radii.tile),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.l),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(icon, size: 22, color: scheme.onSurface),
              ),
              const SizedBox(width: Spacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null) ...[
                      Semantics(
                        header: true,
                        child: Text(title!, style: theme.textTheme.titleSmall),
                      ),
                      const SizedBox(height: Spacing.xs),
                    ],
                    Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
