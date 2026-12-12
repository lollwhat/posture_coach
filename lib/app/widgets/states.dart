import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'buttons.dart';
import 'movement_frame.dart';

/// One look for empty, failed and loading lists across the app.
class _StateBody extends StatelessWidget {
  const _StateBody({
    required this.icon,
    required this.iconColor,
    required this.message,
    this.title,
    this.action,
  });

  final IconData icon;
  final Color iconColor;
  final String message;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.screen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: MovementFrame(
                size: 104,
                child: Icon(icon, size: 42, color: iconColor),
              ),
            ),
            const SizedBox(height: Spacing.m),
            if (title != null) ...[
              Semantics(
                header: true,
                child: Text(
                  title!,
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: Spacing.s),
            ],
            Text(message, style: text.bodyLarge, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: Spacing.l), action!],
          ],
        ),
      ),
    );
  }
}

/// Nothing to show yet, for example History before the first session.
/// [action], if given, is a way on (History's Browse exercises, D62).
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.message, this.title, this.action});

  final String message;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => _StateBody(
    icon: Icons.history_rounded,
    iconColor: CoachColors.of(context).accent,
    message: message,
    title: title,
    action: action,
  );
}

/// Saving or loading failed. Never used for the user's form. Told apart by
/// its icon and wording, in the `error` role (near-black, no red).
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.message,
    this.title,
    this.onRetry,
  });

  final String message;
  final String? title;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => _StateBody(
    icon: Icons.error_outline,
    iconColor: Theme.of(context).colorScheme.error,
    message: message,
    title: title,
    action: onRetry == null
        ? null
        : SecondaryButton(
            label: 'Try again',
            onPressed: onRetry,
            outlined: true,
            expand: false,
          ),
  );
}

/// Something is loading. The spinner carries [label] for screen readers.
class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.label = 'Loading'});

  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      label: label,
      liveRegion: true,
      child: const CircularProgressIndicator(),
    ),
  );
}
