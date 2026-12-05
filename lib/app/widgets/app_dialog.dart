import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'buttons.dart';

/// Asks before a destructive or leaving action (delete all data, leave
/// coaching). [confirmLabel] names the action, e.g. "Delete all my data";
/// never a bare "OK". Resolves `true` only when confirmed.
Future<bool> showAppDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      onConfirm: () => Navigator.of(context).pop(true),
      onCancel: () => Navigator.of(context).pop(false),
    ),
  );
  return confirmed ?? false;
}

class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
    this.cancelLabel = 'Cancel',
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // One scrolling column, title and buttons included: at the largest
    // text sizes a pinned title and buttons leave no room (NF-8).
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              namesRoute: true,
              header: true,
              child: Text(title, style: theme.dialogTheme.titleTextStyle),
            ),
            const SizedBox(height: Spacing.m),
            Text(message, style: theme.dialogTheme.contentTextStyle),
            const SizedBox(height: Spacing.xl),
            SecondaryButton(label: confirmLabel, onPressed: onConfirm),
            const SizedBox(height: Spacing.s),
            SecondaryButton(
              label: cancelLabel,
              onPressed: onCancel,
              outlined: true,
            ),
          ],
        ),
      ),
    );
  }
}
